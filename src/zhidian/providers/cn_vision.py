"""Vision planners with provider-specific Chat Completions options."""
from __future__ import annotations

from ..china import GATEWAYS, VISION_PROVIDERS
from ..config import Config, ConfigError
from .openai_compatible import OpenAICompatibleProvider, build_payload


class VisionProvider(OpenAICompatibleProvider):
    def payload(self, messages, images, max_tokens):
        body = build_payload(self.model, messages, images, max_tokens)
        # Avoid optional OpenAI fields rejected by some compatible gateways.
        body.pop("stream_options")
        body.pop("temperature")
        if self.vendor in {"bailian", "siliconflow"}:
            body["enable_thinking"] = False
        elif self.vendor in {"ark", "zhipu"}:
            body["thinking"] = {"type": "disabled"}
        elif self.vendor == "moonshot":
            body["reasoning_effort"] = "low"
        return body


def create(model: str, config: Config, vendor: str) -> VisionProvider:
    planner = VISION_PROVIDERS[vendor]
    key = config.api_key(vendor)
    if not key or not key.strip():
        raise ConfigError(f"请先在设置中填写{planner.name}的 {planner.account}")
    base = config.base_url(vendor)
    if vendor in GATEWAYS:
        if not base.startswith("https://") or "?" in base or "#" in base or "\\" in base:
            raise ConfigError("中转站需要不含查询参数的 HTTPS 接口地址")
        if vendor == "antdigital" and base != planner.base:
            raise ConfigError("蚂蚁数科仅使用官方接口地址，其他地址请选择自定义中转站")
    return VisionProvider(model, key.strip(), base, vendor=vendor)
