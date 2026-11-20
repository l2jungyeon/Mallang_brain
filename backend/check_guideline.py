"""One explicit provider request with synthetic facts; no raw output or secrets."""
import asyncio
import argparse
import logging
import os

import httpx

from backend.app.guidelines import GuidelineService, GuidelineSettings


async def check_network(transport=None):
    """Unauthenticated probes only; never read or send the API key."""
    for name in ("HTTP_PROXY", "HTTPS_PROXY", "ALL_PROXY", "NO_PROXY",
                 "SSL_CERT_FILE", "SSL_CERT_DIR"):
        print("network_env " + name + "_SET=" + str(bool(os.getenv(name) or os.getenv(name.lower()))).lower())
    async with httpx.AsyncClient(timeout=15, transport=transport, follow_redirects=False,
                                 trust_env=transport is None) as client:
        for method, route in (("GET", "/v1/models"), ("POST", "/v1/responses")):
            try:
                response = await client.request(method, "https://api.openai.com" + route,
                                                json={} if method == "POST" else None)
                try:
                    response.json()
                    kind = "json"
                except ValueError:
                    kind = "non_json"
                print("network_probe route=" + route + " status=" + str(response.status_code) +
                      " format=" + kind + " request_id_present=" +
                      str(bool(response.headers.get("x-request-id"))).lower())
            except httpx.HTTPError as error:
                # Exception text may contain proxy credentials. Print fixed categories only.
                kind = "timeout" if isinstance(error, httpx.TimeoutException) else "connection_error"
                print("network_probe route=" + route + " failure=" + kind)
    return 0


async def check(service):
    result = await service.generate({"analysis_id": "local_diagnostic",
                                     "task_results": [], "domains": []})
    print("guideline_check status=" + result["guideline_status"] +
          " code=" + (result["guideline_error_code"] or "none"))
    return 0 if result["guideline_status"] == "succeeded" else 1


async def check_auth(api_key, transport=None):
    """Read-only models request; no inference or model list output."""
    if not api_key:
        print("auth_probe failure=key_not_configured")
        return 1
    single_token = all(33 <= ord(c) <= 126 for c in api_key)
    repeated_prefix = api_key.count("sk-") > 1
    print("key_shape single_ascii_token=" + str(single_token).lower() +
          " repeated_prefix=" + str(repeated_prefix).lower())
    if not single_token or api_key.lower().startswith("bearer "):
        print("auth_probe failure=malformed_key_value")
        return 1
    try:
        async with httpx.AsyncClient(timeout=15, transport=transport,
                                     trust_env=transport is None, follow_redirects=False) as client:
            response = await client.get("https://api.openai.com/v1/models",
                                        headers={"Authorization": "Bearer " + api_key})
        try:
            response.json()
            kind = "json"
        except ValueError:
            kind = "non_json"
        print("auth_probe status=" + str(response.status_code) + " format=" + kind +
              " request_id_present=" + str(bool(response.headers.get("x-request-id"))).lower())
        return 0 if response.status_code == 200 else 1
    except httpx.HTTPError as error:
        kind = "timeout" if isinstance(error, httpx.TimeoutException) else "connection_error"
        print("auth_probe failure=" + kind)
        return 1


def main(argv=None):
    logging.basicConfig(level=logging.WARNING)
    parser = argparse.ArgumentParser(description=__doc__)
    group = parser.add_mutually_exclusive_group()
    group.add_argument("--network-only", action="store_true",
                        help="No key or generation; unauthenticated HTTPS probes only")
    group.add_argument("--auth-only", action="store_true",
                       help="Read-only authenticated models request; no generation")
    args = parser.parse_args(argv)
    if args.network_only:
        return asyncio.run(check_network())
    if args.auth_only:
        return asyncio.run(check_auth(os.getenv("OPENAI_API_KEY", "").strip()))
    # No files or key echo. Reads the invoking shell's environment.
    try:
        settings = GuidelineSettings.from_env()
    except ValueError:
        print("guideline_check status=failed code=INVALID_GUIDELINE_MODE")
        return 1
    if settings.mode == "bedrock":
        # 값은 출력하지 않고 어떤 자격 증명 경로가 보이는지만 출력한다.
        print("bedrock_env region=" + settings.region + " model=" + settings.model +
              " fallback=" + (settings.fallback_model or "none") +
              " bearer_token_set=" + str(bool(os.getenv("AWS_BEARER_TOKEN_BEDROCK"))).lower() +
              " access_key_env_set=" + str(bool(os.getenv("AWS_ACCESS_KEY_ID"))).lower() +
              " profile_set=" + str(bool(os.getenv("AWS_PROFILE"))).lower())
    elif settings.mode != "openai" or not settings.api_key or not settings.model:
        print("guideline_check status=failed code=LLM_NOT_CONFIGURED")
        return 1
    return asyncio.run(check(GuidelineService(settings)))


if __name__ == "__main__":
    raise SystemExit(main())
