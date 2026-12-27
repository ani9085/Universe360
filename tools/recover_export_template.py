#!/usr/bin/env python3
"""예전에 내보낸 Godot Windows 실행 파일에서 내보내기 템플릿을 되살린다.

Godot 은 "템플릿 exe + 게임 데이터(PCK)" 를 이어 붙여 실행 파일을 만든다(embed_pck). 그래서 같은 엔진 버전으로
예전에 내보낸 exe 가 있으면, PE 헤더의 'pck' 구역이 가리키는 지점에서 잘라 템플릿 부분만 꺼낼 수 있다.
공식 템플릿(약 1 GB)을 내려받지 않고도 내보낼 수 있게 하려는 임시 방편이다.

    python tools/recover_export_template.py <예전 exe> <출력 템플릿 exe>

그 다음 export_presets.cfg 의 [preset.0.options] 에 아래 두 줄을 잠시 넣고 내보낸다(커밋하지 않는다).

    custom_template/release="<출력 템플릿 exe 의 절대 경로>"
    custom_template/debug="<출력 템플릿 exe 의 절대 경로>"

    godot --headless --path . --export-release "Windows x64" build/windows/DearUniverse.exe

주의: 예전 exe 를 만든 Godot 버전과 지금 쓰는 에디터 버전이 같아야 한다.
"""
import struct
import sys


def main(source: str, target: str) -> None:
    data = bytearray(open(source, "rb").read())
    pe = struct.unpack_from("<I", data, 0x3C)[0]
    if bytes(data[pe:pe + 4]) != b"PE\0\0":
        raise SystemExit("PE 실행 파일이 아닙니다.")
    section_count = struct.unpack_from("<H", data, pe + 6)[0]
    optional_size = struct.unpack_from("<H", data, pe + 20)[0]
    table = pe + 24 + optional_size
    cut = None
    for index in range(section_count):
        offset = table + index * 40
        if bytes(data[offset:offset + 8]).rstrip(b"\0") == b"pck":
            cut = struct.unpack_from("<I", data, offset + 20)[0]
            struct.pack_into("<II", data, offset + 16, 0, 0)  # SizeOfRawData, PointerToRawData 를 비운다
    if cut is None or bytes(data[cut:cut + 4]) != b"GDPC":
        raise SystemExit("'pck' 구역에 붙은 게임 데이터를 찾지 못했습니다(embed_pck 로 내보낸 exe 가 아닙니다).")
    with open(target, "wb") as handle:
        handle.write(bytes(data[:cut]))
    print(f"템플릿 {cut:,} 바이트를 {target} 에 썼습니다.")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit(__doc__)
    main(sys.argv[1], sys.argv[2])
