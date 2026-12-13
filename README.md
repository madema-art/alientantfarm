# Alien Ant Farm

**First Light · 0.1.0** is a single-player artificial-life sandbox for Windows x64. Enter a world and give it a little time. No tasks are required. The title scene is a separate live world.

## Play

Extract the Windows package and run **Install.bat**. It installs to `D:\Alien Ant Farm` and creates a desktop shortcut. See [installation and updates](docs/windows.md) for other locations, verification, private downloads and save backups.

Use **F1** or **Menu → Controls** for the field guide. **H** hides the interface and **Esc** brings it back. On Xbox use **View** to hide and **B** to return. **F11** toggles fullscreen. **F5** saves. The game also saves every 90 seconds in play, on world changes and on normal exit. Worlds continue in the background during active play. Menus suspend the current world. There is no offline time jump.

The **Worlds** menu offers six independent slots. **Create** starts a new world. **Fork** copies the current world into an empty slot and continues there. **Reset** requires confirmation. Each world keeps one recovery copy. Keep separate backups before experimenting with new versions.

## Development

Use the existing checkout in Codex Cloud. No paid tools, editor plugins, external content servers or Git LFS are required. With stock Godot 4.7.2 on the path, run from the repository root.

```bash
godot --headless --import
bash distribution/test.sh
godot
```

Use a graphical session for the last command. For a clean Linux machine see [pinned dependencies and packaging](docs/windows.md#build-and-release). When the home directory is read-only set writable XDG_CACHE_HOME, XDG_CONFIG_HOME and XDG_DATA_HOME before running any tools.

* [Local diagnostics and performance measurements](docs/performance.md)
* [Studio technology research](docs/tooling.md)
* [Engineering notes and roadmap](docs/studio.md)
* [Simulation design and testing, with spoilers](docs/ecology.md)

Original game code, geometry, music, sounds, world shaders and icon were created for Alien Ant Farm. [Manrope](https://github.com/google/fonts/tree/main/ofl/manrope) and [Cormorant Garamond](https://github.com/google/fonts/tree/main/ofl/cormorantgaramond) are distributed under their SIL Open Font Licenses in art/. Packages include Godot's MIT license and third-party notices. The icon master is tools/sigil.svg. Runtime meshes, pigments, movement and audio are synthesized locally.
