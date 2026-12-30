"""Expose the native packaging tests to the workspace desktop test runner."""
import subprocess
import sys
import tempfile
from pathlib import Path
from xml.etree import ElementTree

with tempfile.TemporaryDirectory() as temp:
    report = Path(temp) / "results.xml"
    subprocess.run([
        sys.executable, "-m", "pytest", "--junitxml", str(report),
        "tests/test_dmg_runtime_fetch.py", "tests/test_bundle_signing.py",
        "tests/test_desktop_package.py",
    ], check=True)
    cases = ElementTree.parse(report).findall(".//testcase")
    passed = sum(not any(c.tag in {"failure", "error", "skipped"} for c in case) for case in cases)
    print(f"桌面打包检查（pytest） {passed} 条测试通过")
