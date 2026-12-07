"""Cook the three Nest landmarks using the installed Civilization VI SDK."""

import argparse
import copy
import ctypes
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile
import xml.etree.ElementTree as ET

from CookMaterials import prepare_materials, SOURCE, WINDOWS


def write_xml(element, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    ET.indent(element, space="  ")
    ET.ElementTree(element).write(path, encoding="utf-8", xml_declaration=True)


def bool_param(values, name, enabled):
    value = ET.SubElement(values, "Element", {"class": "AssetObjects..BoolValue"})
    ET.SubElement(value, "m_bValue").text = str(enabled).lower()
    ET.SubElement(value, "m_ParamName", text=name)


def make_geometry(pantry, templates, editor, importer, name, filename):
    folder = pantry / "Geometries"
    path = folder / (name + ".fgx")
    result = importer(os.fsencode(SOURCE / filename), name.encode(), os.fsencode(path), 0, 0, None)
    if not result or not path.is_file():
        raise RuntimeError(f"Firaxis failed to export {name} from {filename}")
    geometry = json.loads(subprocess.check_output(
        ["powershell", "-NoProfile", "-File", str(SOURCE / "ReadGeometry.ps1"), str(editor), str(path)], text=True
    ))
    if geometry["name"] != name or not geometry["indices"] or geometry["indices"] % 3:
        raise ValueError(f"Unexpected native mesh for {filename}: {geometry}")
    doc = copy.deepcopy(templates.find("AssetObjects..GeometryInstance"))
    for elem in doc.iter():
        if "text" in elem.attrib:
            elem.set("text", elem.get("text").replace("WingsNestSkyline", name))
    mesh = doc.find("m_Meshes/Element")
    mesh.find("m_nPrimitiveCount").text = str(geometry["indices"] // 3)
    mesh.find("m_nVertexCount").text = str(geometry["vertices"])
    for group in geometry["groups"]:
        node = ET.SubElement(mesh.find("m_Groups"), "Element")
        ET.SubElement(node, "m_Name", text=group["material"])
        ET.SubElement(node, "m_nFirstPrim").text = str(group["first"])
        ET.SubElement(node, "m_nPrims").text = str(group["count"])
    write_xml(doc, folder / (name + ".geo"))
    print(f"{name}: {geometry['vertices']} vertices, {geometry['indices'] // 3} triangles", flush=True)
    return {g["material"] for g in geometry["groups"]}


def make_asset(pantry, templates, name, groups, suffix, child, states):
    palette = {"NestWindow" + c: "WingsNestWindow" + c for c in WINDOWS} if child else {"NestFacade": "WingsNestGlass"}
    if not groups or groups - set(palette):
        raise ValueError(f"Unknown or missing FBX materials for {name}: {sorted(groups)}")
    ast = copy.deepcopy(templates.find("AssetObjects..AssetInstance"))
    ast.find("m_Name").set("text", name)
    model = ast.find("m_GeometrySet/m_ModelInstances/Element")
    for key in ("m_Name", "m_GeoName"):
        model.find(key).set("text", name)
    group_states = model.find("m_GroupStates")
    template = group_states[0]
    group_states.clear()
    for group, material in palette.items():
        if group not in groups:
            continue
        for state in states:
            node = copy.deepcopy(template)
            for key, text in (("m_StateName", state), ("m_GroupName", group), ("m_MeshName", name)):
                node.find(key).set("text", text)
            for slot in node.findall("m_Values/m_Values/Element"):
                key = slot.find("m_ParamName").get("text")
                if key == "Material":
                    slot.find("m_ObjectName").set("text", material)
                elif key == "EmissiveEnabled":
                    slot.find("m_bValue").text = str(state in ("Worked", "Unworked")).lower()
            group_states.append(node)
    params = ast.find("m_CookParams/m_Values")
    bool_param(params, "SnowOn", False)
    bool_param(params, "CastShadows", not child)
    bool_param(params, "CastAO", not child)
    points = ast.find(".//m_attachmentPoints/m_Points")
    if not child:
        attachment = copy.deepcopy(ET.parse(SOURCE / "NestAttachments.xml").getroot()[0])
        entry = "DIS_WINGS_NEST_WINDOWS" + ("_" + suffix.upper() if suffix else "")
        attachment.find(".//m_EntryName").set("text", entry)
        attachment.find("m_BoneName").set("text", name)
        attachment.find("m_ModelInstanceName").set("text", name)
        attachment.find("m_Name").set("text", "NestFacadeWindows" + suffix)
        points.append(attachment)
    write_xml(ast, pantry / "Assets" / (name + ".ast"))
    if not suffix and not child:
        ast.find("m_Name").set("text", "Error/TileBase_Error_Asset")
        points.clear()
        write_xml(ast, pantry / "Assets/Error/TileBase_Error_Asset.ast")


def cook(stage, destination, sdk):
    editor = sdk / "AssetEditor"
    config = sdk / "Cooker/Civ6.cfg"
    pantry, output = stage / "pantry", stage / "BLPs"
    for directory in ("Geometries", "Materials", "Textures", "XLPs", "Assets"):
        (pantry / directory).mkdir(parents=True)
    (output / "landmarks").mkdir(parents=True)
    templates = ET.parse(SOURCE / "LandmarkTemplates.xml").getroot()
    prepare_materials(pantry, config, templates.find("AssetObjects..TextureInstance"))
    for cls in ("FOWLineDrawing", "BurnMaterial", "SnowMaterial"):
        fallback = copy.deepcopy(templates.find("AssetObjects..MaterialInstance"))
        fallback.find("m_ClassName").set("text", cls)
        fallback.find("m_Name").set("text", "WingsSisyphe" + cls)
        write_xml(fallback, pantry / "Materials" / ("WingsSisyphe" + cls + ".mtl"))
    asset_class = next(e for e in ET.parse(config).iter("Element")
                       if e.get("class") == "AssetObjects..AssetClass" and e.find("m_Name").get("text") == "TileBase")
    states = [s.get("text") for s in asset_class.findall("m_States/Element/m_Name")]
    xlp = templates.find("AssetObjects..XLP")
    with os.add_dll_directory(str(editor)):
        importer = ctypes.WinDLL(str(editor / "FbxImporter_Release.dll")).ExportFBXScene
        importer.argtypes = [ctypes.c_char_p] * 3 + [ctypes.c_int, ctypes.c_int, ctypes.c_void_p]
        importer.restype = ctypes.c_int
        for suffix in ("", "Market", "Terrace"):
            for child in (False, True):
                name = ("WingsNestWindows" if child else "WingsNestSkyline") + suffix
                filename = ("NestWindows" if child else "Nest") + suffix + ".fbx"
                groups = make_geometry(pantry, templates, editor, importer, name, filename)
                make_asset(pantry, templates, name, groups, suffix, child, states)
                entry = ET.SubElement(xlp.find("m_Entries"), "Element")
                identifier = ("DIS_WINGS_NEST_WINDOWS" if child else "DIS_WINGS_NEST")
                ET.SubElement(entry, "m_EntryID", text=identifier + ("_" + suffix.upper() if suffix else ""))
                ET.SubElement(entry, "m_ObjectName", text=name)
    package = pantry / "XLPs/WingsNest.xlp"
    write_xml(xlp, package)
    result = subprocess.run([str(sdk / "Cooker/Civ6AssetCooker_FinalRelease.exe"), "--platform", "Windows",
                             "--mode", "XLP", "--pantry", str(pantry), "--stewpot", str(output),
                             "--config", str(config), str(package)], cwd=stage, capture_output=True, text=True)
    print(result.stdout, result.stderr, flush=True)
    if result.returncode or "XLP cook completed with success" not in result.stdout:
        raise RuntimeError("The native Landmark cook failed")
    files = [p for p in output.rglob("*") if p.is_file()]
    if not (output / "landmarks/wingsnest.blp").is_file() or not any(p.parent.name == "SHARED_DATA" for p in files):
        raise RuntimeError("Missing native landmark or shared texture output")
    for path in files:
        dest = destination / path.relative_to(output)
        dest.parent.mkdir(parents=True, exist_ok=True)
        if not dest.exists() or path.read_bytes() != dest.read_bytes():
            shutil.copyfile(path, dest)
    return files


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--sdk", type=Path, default=Path(os.environ["ProgramFiles(x86)"]) /
                        "Steam/steamapps/common/Sid Meier's Civilization VI SDK/AssetModTools")
    parser.add_argument("--destination", type=Path, default=SOURCE.parent / "WingsOfTheCity/Platforms/Windows/BLPs")
    parser.add_argument("--work-dir", type=Path, help="Keep native diagnostics in a newly created directory")
    args = parser.parse_args()
    if args.work_dir:
        stage = args.work_dir.resolve()
        stage.mkdir(parents=True, exist_ok=False)
        cook(stage, args.destination.resolve(), args.sdk.resolve())
    else:
        with tempfile.TemporaryDirectory(prefix="WingsNestCook-") as path:
            cook(Path(path), args.destination.resolve(), args.sdk.resolve())
