"""Mainland vision planners. Keep the speech-only dashscope URL separate."""
from typing import NamedTuple


class Planner(NamedTuple):
    name: str
    account: str
    model: str
    base: str


PLANNERS = {
    "bailian": Planner("通义千问", "DASHSCOPE_API_KEY", "qwen3-vl-plus", "https://dashscope.aliyuncs.com/compatible-mode/v1"),
    "ark": Planner("豆包", "ARK_API_KEY", "doubao-seed-2-2-turbo-261215", "https://ark.cn-beijing.volces.com/api/v3"),
    "zhipu": Planner("智谱 GLM", "ZHIPU_API_KEY", "glm-4.6v-flash", "https://open.bigmodel.cn/api/paas/v4"),
    "moonshot": Planner("Kimi", "MOONSHOT_API_KEY", "kimi-k3.2-flash", "https://api.moonshot.cn/v1"),
    "minimax": Planner("MiniMax", "MINIMAX_API_KEY", "MiniMax-M3.1-Flash", "https://api.minimax.cn/v1"),
    "hunyuan": Planner("腾讯混元", "HUNYUAN_API_KEY", "hy4", "https://tokenhub.tencentmaas.com/v1"),
    "siliconflow": Planner("硅基流动", "SILICONFLOW_API_KEY", "Qwen/Qwen3.5-397B-A17B", "https://api.siliconflow.cn/v1"),
}

# Gateways have no universal model ID. Never auto-pick one from a saved key.
GATEWAYS = {
    "antdigital": Planner("蚂蚁数科", "ANTDIGITAL_API_KEY", "", "https://maas-api.antdigital.com/v1"),
    "gateway": Planner("自定义中转站", "GATEWAY_API_KEY", "", ""),
}
VISION_PROVIDERS = {**PLANNERS, **GATEWAYS}
