"""Inspect the actual staged DMG payload when present, without opening the app."""
import json
import plistlib
import subprocess
from pathlib import Path

import pytest

ROOT = Path(__file__).resolve().parents[1]


@pytest.fixture
def contents():
    path = ROOT / "build/dmg/stage/FlyingFree.app/Contents"
    if not path.is_dir():
        pytest.skip("Build the macOS disk image to check its payload")
    return path


def test_distribution_omits_source_install(contents):
    assert not (contents / "Resources/SourceInstall.json").exists()
    assert not list(contents.rglob(".env"))


def test_distribution_identity(contents):
    info = plistlib.loads((contents / "Info.plist").read_bytes())
    assert info["CFBundleIdentifier"] == "com.wangkuanproduct.flyingfree"
    assert info["CFBundleName"] == info["CFBundleDisplayName"] == "Flying Free"
    assert (contents / "Resources/LICENSE").read_bytes() == (ROOT / "LICENSE").read_bytes()
    assert info["CFBundleIconFile"] == "AppIcon"
    assert (contents / "Resources/AppIcon.icns").read_bytes() == (ROOT / "app/Resources/AppIcon.icns").read_bytes()
    assert (contents / "MacOS" / info["CFBundleExecutable"]).is_file()


def test_distribution_chinese_artwork(contents):
    for name in ("zh-Hans.lproj/Localizable.strings", "AppIcon.icns", "BrandMark.png", "BrandTemplate.png"):
        assert (contents / "Resources" / name).stat().st_size > 0


def test_distribution_runtime(contents):
    brain = contents / "Resources/brain"
    manifest = json.loads((brain / "manifest.json").read_text())
    assert manifest["dependencies"]
    assert (brain / manifest["python"]).resolve().is_relative_to(brain)
    subprocess.run([brain / manifest["python"], "-I", "-B", "-c",
                    "from zhidian.tasks import TaskStore; import zhidian.server, objc"],
                   check=True, env={"PATH": "/bin:/sbin"})


def test_distribution_signature(contents):
    subprocess.run(["codesign", "--verify", "--strict", "--deep", contents.parent], check=True)
