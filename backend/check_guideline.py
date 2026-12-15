"""One Claude-in-Amazon-Bedrock guideline request with synthetic facts; no raw output or secrets.

    set -a; . backend/.env; set +a      # GUIDELINE_MODE=bedrock, region and models (no secrets printed)
    backend/.venv/bin/python -m backend.check_guideline

Prints which credential paths are visible (true/false only), then the guideline status and a safe error
code (e.g. LLM_PERMISSION_ERROR when the server's IAM role is denied Bedrock access).
"""
import argparse
import asyncio
import logging
import os

from backend.app.guidelines import GuidelineService, GuidelineSettings

SYNTHETIC_RESULT = {"analysis_id": "local_diagnostic", "task_results": [], "domains": []}


async def check(service):
    result = await service.generate(SYNTHETIC_RESULT)
    print("guideline_check status=" + result["guideline_status"] +
          " code=" + (result["guideline_error_code"] or "none") +
          " model=" + ((result.get("guideline") or {}).get("model") or "none"))
    return 0 if result["guideline_status"] == "succeeded" else 1


def main(argv=None):
    logging.basicConfig(level=logging.WARNING)
    argparse.ArgumentParser(description=__doc__).parse_args(argv)
    try:
        settings = GuidelineSettings.from_env()
    except ValueError:
        print("guideline_check status=failed code=INVALID_GUIDELINE_MODE")
        return 1
    if settings.mode != "bedrock":
        print("guideline_check status=failed code=LLM_NOT_CONFIGURED (GUIDELINE_MODE=bedrock 필요)")
        return 1
    # 값은 출력하지 않고 어떤 자격 증명 경로가 보이는지만 출력한다.
    print("bedrock_env region=" + settings.region + " model=" + settings.model +
          " fallback=" + (settings.fallback_model or "none") +
          " gateway=" + (settings.gateway_url or "none") +
          " llm_api_key_set=" + str(bool(os.getenv("LLM_API_KEY"))).lower() +
          " bearer_token_set=" + str(bool(os.getenv("AWS_BEARER_TOKEN_BEDROCK"))).lower() +
          " access_key_env_set=" + str(bool(os.getenv("AWS_ACCESS_KEY_ID"))).lower() +
          " profile_set=" + str(bool(os.getenv("AWS_PROFILE"))).lower())
    return asyncio.run(check(GuidelineService(settings)))


if __name__ == "__main__":
    raise SystemExit(main())
