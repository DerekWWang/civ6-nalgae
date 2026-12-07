"""Prepare the native Landmark materials and DDS inputs for the Civ VI cooker."""

from pathlib import Path
import copy
import shutil
import struct
import xml.etree.ElementTree as ET

from PIL import Image


SOURCE = Path(__file__).resolve().parent
WINDOWS = {
    "Amber": (8, (255, 207, 136)),
    "Jade": (10, (163, 228, 225)),
    "Gold": (13, (255, 227, 142)),
    "Coral": (15, (255, 147, 98)),
}


def write_texture(directory, name, kind, image, template, options):
    """Write straight RGBA and every mip with matching legacy DDS metadata."""
    width, height = image.size
    if any(n < 4 or n & (n - 1) for n in (width, height)):
        raise ValueError(f"{name} requires power-of-two dimensions of at least 4")
    # The SDK importer reads RGBA8 DDS for this path, including scalar maps.
    # Its Landmark cooker extracts the scalar channel according to the class.
    levels = [image.convert("RGBA")]
    while levels[-1].size != (1, 1):
        size = tuple(max(1, n // 2) for n in levels[-1].size)
        levels.append(levels[-1].resize(size, Image.Resampling.BOX))

    header = [124, 0x2100F, height, width, 4 * width, 0, len(levels)]
    header += [0] * 11
    header += [32, 0x41, 0, 32, 0xFF, 0xFF00, 0xFF0000, 0xFF000000]
    header += [0x401008, 0, 0, 0, 0]
    with (directory / f"{name}.dds").open("wb") as dds:
        dds.write(b"DDS " + struct.pack("<31I", *header))
        for level in levels:
            dds.write(level.tobytes())

    tex = ET.ElementTree(copy.deepcopy(template))
    cls = "Generic_" + kind
    settings = tex.find("m_ExportSettings")
    for field, option in (
        ("eFilterType", "DefaultMipFilter"),
        ("fSupportScale", "DefaultMipSupportScale"), ("fGammaIn", "ExportGammaIn"),
        ("fGammaOut", "ExportGammaOut"),
    ):
        settings.find(field).text = options[cls].findtext(option)
    settings.find("ePixelformat").text = "PF_R8G8B8A8_UNORM"
    for field, text in (("m_Name", name), ("m_ClassName", cls),
                        ("m_Tags/Element", cls), ("m_DataFiles/Element/m_RelativePath", name + ".dds")):
        tex.find(field).set("text", text)
    for field, n in (("m_Width", width), ("m_Height", height), ("m_NumMipMaps", len(levels) - 1)):
        tex.find(field).text = str(n)
    tex.write(directory / f"{name}.tex", encoding="utf-8", xml_declaration=True)


def prepare_materials(pantry, sdk_config, template):
    options = {
        item.find("m_Name").get("text"): item.find("m_Options")
        for item in ET.parse(sdk_config).iter("Element")
        if item.get("class") == "AssetObjects..TextureClass"
    }
    directory = pantry / "Textures"
    with Image.open(SOURCE / "NestFacade.png") as facade, Image.open(SOURCE / "NestEmission.png") as emission:
        if facade.size != emission.size:
            raise ValueError("The Nest color and emissive atlases must share the UV layout")
        write_texture(directory, "WingsNestFacade", "BaseColor", facade, template, options)
        write_texture(directory, "WingsNestEmission", "Emissive", emission, template, options)
        for color, (swatch, night_rgb) in WINDOWS.items():
            prefix = "WingsNestWindow" + color
            day_rgb = facade.getpixel((swatch * 64 + 32, 992))[:3]
            for kind, rgb in (("BaseColor", day_rgb), ("Emissive", night_rgb)):
                write_texture(directory, prefix + kind, kind, Image.new("RGB", (8, 8), rgb), template, options)
    for name, kind, value in (("WingsNestAO", "AO", 255), ("WingsNestGloss", "Gloss", 44)):
        write_texture(directory, name, kind, Image.new("RGB", (4, 4), (value,) * 3), template, options)
    for material in ("WingsNestGlass", *("WingsNestWindow" + color for color in WINDOWS)):
        shutil.copyfile(SOURCE / (material + ".mtl"), pantry / "Materials" / (material + ".mtl"))
