#!/usr/bin/env python3
"""Eksport qilingan htdemucs.onnx ni onnxruntime mos qilib tuzatish.

torch dynamo eksporti ba'zi ScatterND tugunlarida INT32 indeks chiqaradi,
lekin ONNX ScatterND indekslari INT64 bo'lishi shart. Bu skript shunday
indekslarga Cast→INT64 qo'shadi.

    /tmp/demucs_venv/bin/python tool/fix_demucs_onnx.py assets/models/htdemucs.onnx
"""
import sys

import onnx
from onnx import TensorProto, helper


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else "assets/models/htdemucs.onnx"
    m = onnx.load(path)
    g = m.graph

    types = {}
    for vi in list(g.value_info) + list(g.input) + list(g.output):
        types[vi.name] = vi.type.tensor_type.elem_type
    for init in g.initializer:
        types[init.name] = init.data_type

    nodes = list(g.node)
    inserts = {}
    fixed = 0
    for n in nodes:
        if n.op_type == "ScatterND" and len(n.input) >= 2:
            idx = n.input[1]
            if types.get(idx) == TensorProto.INT32:
                cast_out = idx + "_i64"
                cast = helper.make_node(
                    "Cast", [idx], [cast_out],
                    to=TensorProto.INT64, name="CastIdx_" + idx)
                n.input[1] = cast_out
                inserts[id(n)] = cast
                fixed += 1

    if fixed:
        new = []
        for n in nodes:
            if id(n) in inserts:
                new.append(inserts[id(n)])
            new.append(n)
        del g.node[:]
        g.node.extend(new)

    # Flutter'dagi onnxruntime maksimum IR 9 ni qo'llaydi (torch IR 10 chiqaradi).
    ir_changed = False
    if m.ir_version > 9:
        m.ir_version = 9
        ir_changed = True

    if not fixed and not ir_changed:
        print("Tuzatish kerak emas (allaqachon mos).")
        return

    onnx.save_model(m, path, save_as_external_data=False)
    print(f"✅ ScatterND tuzatildi: {fixed} ta | ir_version→9: {ir_changed}")
    print(f"   {path}")


if __name__ == "__main__":
    main()
