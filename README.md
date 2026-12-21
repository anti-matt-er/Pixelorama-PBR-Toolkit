<p align="center">
  <img width="256" height="256" src="src/Extensions/PBRToolkit/assets/icon/icon.png">
</p>

# PBR Toolkit

An extension for [Pixelorama](https://github.com/Orama-Interactive/Pixelorama) to assist in the creation of PBR (Physically Based Rendering) assets.

![Screenshot of PBR Toolkit](demo_screenshot.png)

## Features

- Realtime 3D preview - pan, zoom, rotate and choose between a cube mesh (with Minecraft-style UVs) or a simple plane that adapts to the canvas size
- Supports the following texture maps:
  - Albedo (with alpha support)
  - Metallic
  - Roughness
  - Emission
  - Ambient Occlusion
  - Normal (Either painted manually, or bump-mapped from a grayscale height)
- Dedicated export - exports each texture map as a separate file
- Export ORM texture (Ambient Occlusion, Roughness and Metallic packed into the RGB channels)
- Supports individual layers or whole groups. For example you can have an "Albedo" group made up of several layers, not interfering with other layers outside the group
- Dedicated color pickers:
  - Grayscale picker for single-channel textures
  - Normal-map color picker with angular inputs
- Preview custom spatial shaders on the preview plane/cube (custom shaders must contain all the uniforms also in the src/Extensions/PBRToolkit/PBRShader.gdshader shader, which is used by default)


## Planned Features

If there's interest in this extension I plan on implementing the following:

- Support other engine formats (such as ORM channel packings, normal map formats)
- Allow arbitrary channel-packing. So you can select which channels each texture gets mapped to
- Parralax map texture
- Custom preview mesh import

## Version
.pck built with Godot 4.7.1 and Pixelorama 1.2.4 as an internal extension