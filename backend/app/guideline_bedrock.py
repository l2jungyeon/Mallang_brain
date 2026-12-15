"""Claude in Amazon Bedrock provider for the result guideline.

Two transports, same Messages API request:
- direct: bedrock-mantle endpoint with the AWS credential chain (e.g. an EC2 instance role) or
  AWS_BEARER_TOKEN_BEDROCK (an Amazon Bedrock API key);
- gateway: the course's Bedrock gateway (settings.gateway_url, Anthropic-compatible) with the key in
  LLM_API_KEY. Used when the server's IAM role cannot call Bedrock.
Nothing here logs provider messages, request bodies, model output, or credentials.
"""
import base64
import json
import logging
import os

import anthropic

from .guidelines import OUTPUT_SCHEMA, SYSTEM_PROMPT, GuidelineFailure, user_message, validate_output

logger = logging.getLogger(__name__)


def _json_text(text):
    """게이트웨이를 거친 일부 모델은 JSON 형식 지정을 무시하고 ```json 블록으로 감싼다. 바깥 { … } 만 꺼낸다."""
    if not isinstance(text, str):
        return text
    s = text.strip()
    if s.startswith("```"):
        s = s.split("\n", 1)[1] if "\n" in s else ""
        s = s.rsplit("```", 1)[0]
    start, end = s.find("{"), s.rfind("}")
    return s[start:end + 1] if 0 <= start < end else s


class BedrockGuidelineProvider:
    name = "bedrock"

    def __init__(self, settings, client=None):
        self.settings = settings
        self._client = client

    def client(self):
        if self._client is None:
            # Retries are handled below (fallback model), so one model call never exceeds the timeout.
            timeout = max(10.0, self.settings.timeout_seconds / 2 - 2)
            if self.settings.gateway_url:
                key = os.getenv("LLM_API_KEY", "").strip()
                if not key:
                    raise GuidelineFailure("LLM_NOT_CONFIGURED")
                self._client = anthropic.AsyncAnthropic(base_url=self.settings.gateway_url, api_key=key,
                                                        timeout=timeout, max_retries=0)
            else:
                self._client = anthropic.AsyncAnthropicBedrockMantle(
                    aws_region=self.settings.region, timeout=timeout, max_retries=0)
        return self._client

    def _log(self, model, error):
        logger.warning("guideline_provider_rejected provider=bedrock model=%s class=%s http_status=%s",
                       model, type(error).__name__, getattr(error, "status_code", "none"))

    async def _call(self, model, snapshot, image=None):
        content = user_message(snapshot)
        if image:
            # 사용자가 그린 시계 그림(앱이 만든 640×640 PNG). 그림 설명(drawing_note)에만 쓴다.
            content = [
                {"type": "image", "source": {"type": "base64", "media_type": "image/png",
                                             "data": base64.b64encode(image).decode("ascii")}},
                {"type": "text", "text": content},
            ]
        return await self.client().messages.create(
            model=model,
            max_tokens=16000,
            system=SYSTEM_PROMPT,
            messages=[{"role": "user", "content": content}],
            output_config={"effort": "low", "format": {"type": "json_schema", "schema": OUTPUT_SCHEMA}},
        )

    async def generate(self, snapshot, image=None):
        s = self.settings
        if not s.model:
            raise GuidelineFailure("LLM_NOT_CONFIGURED")
        models = [s.model]
        if s.fallback_model and s.fallback_model != s.model:
            models.append(s.fallback_model)
        last = "LLM_PROVIDER_ERROR"
        for model in models:
            try:
                message = await self._call(model, snapshot, image)
            except anthropic.CredentialsError as error:
                self._log(model, error)
                raise GuidelineFailure("LLM_NOT_CONFIGURED") from None
            except anthropic.NotFoundError as error:
                # Model not offered or not enabled for this AWS account: try the fallback model.
                self._log(model, error)
                last = "LLM_MODEL_UNAVAILABLE"
                continue
            except anthropic.PermissionDeniedError as error:
                self._log(model, error)
                last = "LLM_PERMISSION_ERROR"
                continue
            except anthropic.AuthenticationError as error:
                self._log(model, error)
                raise GuidelineFailure("LLM_AUTH_ERROR") from None
            except anthropic.RateLimitError as error:
                self._log(model, error)
                raise GuidelineFailure("LLM_RATE_LIMIT") from None
            except anthropic.BadRequestError as error:
                self._log(model, error)
                if self.settings.gateway_url:
                    # The gateway answers 400 "Invalid model name" for a model not opened to the course.
                    last = "LLM_REQUEST_ERROR"
                    continue
                raise GuidelineFailure("LLM_REQUEST_ERROR") from None
            except anthropic.UnprocessableEntityError as error:
                # Gateway 422 budget_exceeded: per-person or course budget used up.
                self._log(model, error)
                raise GuidelineFailure("LLM_QUOTA_EXHAUSTED") from None
            except anthropic.APIStatusError as error:
                # 게이트웨이·Bedrock 일시 오류(5xx 등): 대체 모델로 한 번 더.
                self._log(model, error)
                last = "LLM_PROVIDER_ERROR"
                continue
            except anthropic.APITimeoutError as error:
                self._log(model, error)
                raise GuidelineFailure("LLM_TIMEOUT") from None
            except anthropic.APIConnectionError as error:
                # 순간 연결 끊김: 대체 모델로 한 번 더.
                self._log(model, error)
                last = "LLM_CONNECTION_ERROR"
                continue
            if message.stop_reason == "refusal":
                # Hand-rolled refusal fallback: re-send the same request on the fallback model.
                logger.warning("guideline_provider_refused provider=bedrock model=%s", model)
                last = "LLM_REFUSED"
                continue
            if message.stop_reason == "max_tokens":
                raise GuidelineFailure("LLM_INCOMPLETE")
            text = next((block.text for block in message.content if block.type == "text"), None)
            try:
                payload = json.loads(_json_text(text))
                if not isinstance(payload, dict):
                    raise GuidelineFailure("LLM_INVALID_OUTPUT")
                # 빠른 기본 모델이 형식·사실 검증을 못 넘기면 대체 모델로 한 번 더 받는다.
                validate_output(payload, snapshot, drawing=image is not None)
            except (TypeError, ValueError):
                logger.warning("guideline_output_rejected provider=bedrock model=%s code=LLM_INVALID_OUTPUT", model)
                last = "LLM_INVALID_OUTPUT"
                continue
            except GuidelineFailure as failure:
                logger.warning("guideline_output_rejected provider=bedrock model=%s code=%s", model, str(failure))
                last = str(failure) or "LLM_INVALID_OUTPUT"
                continue
            payload["_model"] = model
            return payload
        raise GuidelineFailure(last)
