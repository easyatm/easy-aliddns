#!/usr/bin/env python3
"""在 Windows 本机组装 easy-aliddns 的 OpenWrt ipk 包。"""

from __future__ import annotations

import shutil
import tarfile
from datetime import datetime
from pathlib import Path

PACKAGE_NAME = "luci-app-easy-aliddns"
VERSION_PREFIX = "1.0"
ARCHITECTURE = "all"
ROOT_DIR = Path(__file__).resolve().parent
DIST_DIR = ROOT_DIR / "dist"
TEMP_DIR = ROOT_DIR / ".ipk-build"

EXECUTABLE_PATHS = {
    "etc/init.d/easy-aliddns",
    "etc/hotplug.d/iface/99-easy-aliddns",
    "usr/bin/easy-aliddns",
}

FILES_DIR = ROOT_DIR / "files"


def normalized_name(path: Path) -> str:
    return "./" + path.as_posix().lstrip("./")


def add_directory(archive: tarfile.TarFile, relative_path: Path) -> None:
    info = tarfile.TarInfo(normalized_name(relative_path))
    info.type = tarfile.DIRTYPE
    info.mode = 0o755
    info.uid = info.gid = 0
    archive.addfile(info)


def add_file(archive: tarfile.TarFile, source: Path, relative_path: Path) -> None:
    info = tarfile.TarInfo(normalized_name(relative_path))
    info.size = source.stat().st_size
    info.mode = 0o755 if relative_path.as_posix() in EXECUTABLE_PATHS else 0o644
    info.uid = info.gid = 0
    with source.open("rb") as file:
        archive.addfile(info, file)


def make_tar_gz(source_dir: Path, output_file: Path, executable_names: set[str] | None = None, executable_paths: set[str] | None = None) -> None:
    executable_names = executable_names or set()
    executable_paths = executable_paths or set()
    with tarfile.open(output_file, "w:gz") as archive:
        add_directory(archive, Path("."))
        for path in sorted(source_dir.rglob("*")):
            relative_path = path.relative_to(source_dir)
            if path.is_dir():
                add_directory(archive, relative_path)
            else:
                info = tarfile.TarInfo(normalized_name(relative_path))
                info.size = path.stat().st_size
                info.mode = 0o755 if path.name in executable_names or relative_path.as_posix() in executable_paths else 0o644
                info.uid = info.gid = 0
                with path.open("rb") as file:
                    archive.addfile(info, file)


def validate_payload() -> None:
    if not FILES_DIR.is_dir():
        raise FileNotFoundError(f"缺少目标文件目录：{FILES_DIR}")
    if not any(path.is_file() for path in FILES_DIR.rglob("*")):
        raise FileNotFoundError(f"目标文件目录为空：{FILES_DIR}")


def write_control(control_dir: Path, version: str) -> None:
    control_dir.mkdir(parents=True, exist_ok=True)
    (control_dir / "control").write_text(
        "\n".join(
            [
                f"Package: {PACKAGE_NAME}",
                f"Version: {version}",
                f"Architecture: {ARCHITECTURE}",
                "Depends: luci-base, openssl-util, jsonfilter",
                "Description: 阿里云动态 DNS 更新工具",
                "",
            ]
        ),
        encoding="utf-8",
        newline="\n",
    )
    (control_dir / "conffiles").write_text("/etc/config/easy-aliddns\n", encoding="utf-8", newline="\n")
    (control_dir / "postinst").write_text(
        "\n".join(
            [
                "#!/bin/sh",
                '[ -n "${IPKG_INSTROOT:-}" ] || {',
                "    if /etc/init.d/easy-aliddns running; then",
                "        /etc/init.d/easy-aliddns restart >/dev/null 2>&1 || true",
                "    fi",
                "}",
                "exit 0",
                "",
            ]
        ),
        encoding="utf-8",
        newline="\n",
    )


def build_ipk() -> Path:
    version = f"{VERSION_PREFIX}.{datetime.now().strftime('%y%m%d%H%M%S')}"
    output_name = f"{PACKAGE_NAME}-{version}.ipk"
    package_dir = TEMP_DIR / PACKAGE_NAME
    control_dir = package_dir / "control"

    shutil.rmtree(TEMP_DIR, ignore_errors=True)
    try:
        write_control(control_dir, version)
        validate_payload()

        debian_binary = package_dir / "debian-binary"
        control_archive = package_dir / "control.tar.gz"
        data_archive = package_dir / "data.tar.gz"
        debian_binary.write_bytes(b"2.0\n")
        make_tar_gz(control_dir, control_archive, {"preinst", "postinst", "prerm", "postrm"})

        make_tar_gz(FILES_DIR, data_archive, executable_paths=EXECUTABLE_PATHS)

        DIST_DIR.mkdir(exist_ok=True)
        for old_package in DIST_DIR.glob(f"{PACKAGE_NAME}-*.ipk"):
            old_package.unlink()

        output_file = DIST_DIR / output_name
        with tarfile.open(output_file, "w:gz") as archive:
            for member_name, source in (
                ("debian-binary", debian_binary),
                ("control.tar.gz", control_archive),
                ("data.tar.gz", data_archive),
            ):
                info = tarfile.TarInfo(member_name)
                info.size = source.stat().st_size
                info.mode = 0o644
                info.uid = info.gid = 0
                with source.open("rb") as file:
                    archive.addfile(info, file)
        return output_file
    finally:
        shutil.rmtree(TEMP_DIR, ignore_errors=True)


def main() -> None:
    output_file = build_ipk()
    print(f"打包完成：{output_file}")


if __name__ == "__main__":
    main()
