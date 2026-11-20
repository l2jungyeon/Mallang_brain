"""Claude in Amazon Bedrock (bedrock-mantle endpoint) provider for the result guideline.

Credentials come only from the server environment through the Anthropic SDK: the AWS credential
chain (e.g. an EC2 instance role) or AWS_BEARER_TOKEN_BEDROCK (an Amazon Bedrock API key).
Nothing here logs provider messages, request bodies, model output, or credentials.
"""
import json
import logging

import anthropic

from .guidelines import OUTPUT_SCHEMA, SYSTEM_PROMPT, GuidelineFailure, user_message

logger = logging.getLogger(__name__)


class BedrockGuidelineProvider:
    name = "bedrock"

    def __init__(self, settings, client=None):
        self.settings = settings
        self._client = client

    def client(self):
        if self._client is None:
            # Retries are handled below (fallback model), so one model call never exceeds the timeout.
            self._client = anthropic.AsyncAnthropicBedrockMantle(
                aws_region=self.settings.region,
                timeout=max(10.0, self.settings.timeout_seconds / 2 - 2),
                max_retries=0,
            )
        return self._client

    def _log(self, model, error):
        logger.warning("guideline_provider_rejected provider=bedrock model=%s class=%s http_status=%s",
                       model, type(error).__name__, getattr(error, "status_code", "none"))

    async def _call(self, model, snapshot):
        return await self.client().messages.create(
            model=model,
            max_tokens=16000,
            system=SYSTEM_PROMPT,
            messages=[{"role": "user", "content": user_message(snapshot)}],
            output_config={"effort": "low", "format": {"type": "json_schema", "schema": OUTPUT_SCHEMA}},
        )

    async def generate(self, snapshot):
        s = self.settings
        if not s.model:
            raise GuidelineFailure("LLM_NOT_CONFIGURED")
        models = [s.model]
        if s.fallback_model and s.fallback_model != s.model:
            models.append(s.fallback_model)
        last = "LLM_PROVIDER_ERROR"
        for model in models:
            try:
                message = await self._call(model, snapshot)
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
                raise GuidelineFailure("LLM_REQUEST_ERROR") from None
            except anthropic.APIStatusError as error:
                self._log(model, error)
                raise GuidelineFailure("LLM_PROVIDER_ERROR") from None
            except anthropic.APITimeoutError as error:
                self._log(model, error)
                raise GuidelineFailure("LLM_TIMEOUT") from None
            except anthropic.APIConnectionError as error:
                self._log(model, error)
                raise GuidelineFailure("LLM_CONNECTION_ERROR") from None
            if message.stop_reason == "refusal":
                # Hand-rolled refusal fallback: re-send the same request on the fallback model.
                logger.warning("guideline_provider_refused provider=bedrock model=%s", model)
                last = "LLM_REFUSED"
                continue
            if message.stop_reason == "max_tokens":
                raise GuidelineFailure("LLM_INCOMPLETE")
            text = next((block.text for block in message.content if block.type == "text"), None)
            try:
                payload = json.loads(text)
            except (TypeError, ValueError):
                raise GuidelineFailure("LLM_INVALID_OUTPUT") from None
            if not isinstance(payload, dict):
                raise GuidelineFailure("LLM_INVALID_OUTPUT")
            payload["_model"] = model
            return payload
        raise GuidelineFailure(last)
