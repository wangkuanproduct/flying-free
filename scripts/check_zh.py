"""Check the Simplified Chinese macOS UI catalog with system plutil."""
import json
import re
import subprocess
from pathlib import Path

app = Path(__file__).resolve().parents[1] / "app"
table = app / "Resources/zh-Hans.lproj/Localizable.strings"
values = json.loads(subprocess.check_output(["plutil", "-convert", "json", "-o", "-", str(table)]))
errors = []
if len(re.findall(r'^\s*"', table.read_text(), re.M)) != len(values):
    errors.append("请检查重复键或非单行词条")
for key, value in values.items():
    required = set(re.findall(r"@[1-9]", key))
    if key == "Planned @1 step@2. Nothing was clicked.":
        required.discard("@2")  # English plural suffix
    if re.findall(r"%\.\d+f", key) != re.findall(r"%\.\d+f", value):
        errors.append(f"数字格式不匹配 {key}")
    if not value.strip() or required != set(re.findall(r"@[1-9]", value)):
        errors.append(f"译文为空或占位符不匹配 {key}")
for source in (app / "Sources").rglob("*.swift"):
    for token in re.findall(r'L10n\.tr\(("(?:[^"\\]|\\.)*")', source.read_text()):
        if json.loads(token) not in values:
            errors.append(f"{source.name} 缺少译文 {token}")
if errors:
    raise SystemExit("\n".join(errors))
print(f"简体中文词表检查通过，共 {len(values)} 条")
