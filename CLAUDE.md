# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## Project Overview

pgAdmin3 LTS is a maintenance fork of pgAdmin3, a GUI administration and development platform for PostgreSQL. This codebase is written in C++ using wxWidgets for the UI framework. While pgAdmin3 has been superseded by pgAdmin4, this fork exists to preserve the codebase and provide compatibility with modern PostgreSQL versions (currently supports up to PostgreSQL 19).

**Important**: This is a maintenance-only project with no active leadership or commitments to maintain future PostgreSQL compatibility. Upstream provides no binaries. This fork's GitHub releases ship builds from CI: a Windows x64 MSI and portable zip, Debian packages for Ubuntu 22.04 and 24.04, and a macOS arm64 disk image.

## Build System

### Prerequisites
- **Linux/Unix**: wxGTK 3.0 or 3.2 (GTK 3), libpq, libxml2, libxslt, libssh2 1.10.0+, OpenSSL (default) or libgcrypt, GNU autoconf, automake and gcc; Sphinx for the docs
- **Windows (x64 only)**: Microsoft Visual C++ 2019 (v142), Windows 10 Platform SDK, WiX toolset v3, wxMSW 3.0.5+ (`vc142_x64` binaries), libssh2 1.10.0+, PostgreSQL 64-bit binaries (CI uses 19.0)
- **macOS (arm64)**: Xcode command line tools, Homebrew `wxwidgets@3.2` (or `wxwidgets`), `libpq`, `libssh2`, `libxml2`, `libxslt`, `openssl@3`, `gettext`, `autoconf`, `automake`, `pkgconf`, `dylibbundler`

### Building on Linux/Unix

CI (`.github/workflows/ubuntubuild.yml`) builds on Ubuntu 22.04 (wxWidgets 3.0) and 24.04 (wxWidgets 3.2).

```bash
# Dependencies (Debian/Ubuntu): use libwxgtk3.0-gtk3-dev on Ubuntu 22.04
sudo apt-get install build-essential autoconf automake autotools-dev \
    libpq-dev libwxgtk3.2-dev libxml2-dev libxslt1-dev libssh2-1-dev libssl-dev \
    python3-sphinx python3-sphinxcontrib.htmlhelp

# Bootstrap (required when building from a Git checkout)
./bootstrap

# Configure: --with-wx-version must match the installed wxWidgets (3.0 or 3.2)
./configure --with-wx-version=3.2 --enable-databasedesigner

make -j"$(nproc)"
sudo make install          # installs under /usr/local by default
```

Add `--enable-debug=yes` for a debug build, `--with-pgsql=DIR` for a libpq outside the default paths, `--with-libgcrypt` to use libgcrypt instead of OpenSSL, or `--without-sphinx-build` to skip the docs.

**Debian packages**: `dpkg-buildpackage` builds `pgadmin3-lts`, `pgadmin3-lts-data` and `pgadmin3-lts-doc` from `debian/` (configure options are in `debian/rules`, the version comes from `debian/changelog`). CI attaches them to tag releases.

**RHEL/Fedora variant** (`wxGTK-devel` comes from EPEL on RHEL):
```bash
sudo dnf install gcc-c++ autoconf automake make wxGTK-devel libpq-devel \
    libssh2-devel libxml2-devel libxslt-devel openssl-devel
./bootstrap
./configure --with-wx-version=3.2 --enable-databasedesigner --without-sphinx-build
make -j"$(nproc)"
sudo make install
```

### Building on Windows

Only 64-bit is built and released. EnterpriseDB's 32-bit Windows binaries stop at PostgreSQL 10, whose pg_dump cannot back up newer servers. The solution still has its Win32 configurations, but CI no longer builds them.

- Set environment variables: `%WXWIN%` (wxMSW location), `%PGDIR%` (PostgreSQL x64 location), `%LIBSSH2DIR%` (libssh2 x64 location)
- Open `pgAdmin3.sln` in Visual Studio and build the `x64` platform; the output goes to `pgadmin/x64/Release`
- Copy prerequisite DLLs to the executable directory (wx `*_vc142_x64.dll`, `libpq.dll`, `libssl-3-x64.dll`, `libcrypto-3-x64.dll`, `libssh2.dll` and the VC++ runtime)
- Installer: `cd pkg\win32` then `Make.bat 1.23 142 "<VCToolsRedistInstallDir>" x64`, which writes `pgadmin3-x64.msi`

### Building on macOS

Apple Silicon (arm64) with Homebrew dependencies; `.github/workflows/macbuild.yml` is the reference build.

```bash
# autoconf needs gettext's lib-link.m4; AUTOPOINT=true stops autopoint overwriting config/config.rpath
export ACLOCAL_PATH="$(brew --prefix gettext)/share/gettext/m4:$(brew --prefix)/share/aclocal"
AUTOPOINT=true ./bootstrap
./configure --enable-appbundle --enable-databasedesigner \
    --with-wx="$(brew --prefix wxwidgets@3.2)" --with-wx-version=3.2 \
    --with-pgsql="$(brew --prefix libpq)" --with-libxml2="$(brew --prefix libxml2)" \
    --with-libxslt="$(brew --prefix libxslt)" --with-libssl-prefix="$(brew --prefix openssl@3)" \
    CPPFLAGS="-I$(brew --prefix)/include" LDFLAGS="-L$(brew --prefix)/lib"
make all
make install                 # builds pgAdmin3.app, bundling dylibs via pkg/mac/complete-bundle.sh
pkg/mac/sign-bundle.sh pgAdmin3.app     # ad-hoc signs (CODESIGN_IDENTITY to use a real one), after make install
pkg/mac/create-dmg.sh pgAdmin3-arm64.dmg pgAdmin3.app
```

`make xrc` runs `wxrc` from PATH; Homebrew may only install it as `wxrc-3.2`. The app is ad-hoc signed, not notarized, so macOS 15+ blocks it on first launch until it is allowed in System Settings → Privacy & Security (or the quarantine attribute is removed).

Use `pkg/mac/debug-bundle.sh` to create a development appbundle (`pgAdmin3-debug.app`) that doesn't need rebuilding on each compilation.

### Additional Build Targets

```bash
make doc      # Build HTML documentation (requires Sphinx)
make xrc      # Embed XRC resources
make style    # Apply astyle formatting to enforce coding style
```

## Code Architecture

### Factory Pattern

The codebase uses a factory-based architecture for database objects and UI components:

- **Object Hierarchy**: Database objects (tables, views, functions, etc.) inherit from `pgObject` base class
- **Factories**: Each object type has an associated factory (e.g., `pgTableFactory`) derived from `pgaFactory`
- **Collections**: Object collections (e.g., `pgTableCollection`) group related objects
- **Collection Factories**: Create collections (e.g., `pgTableCollectionFactory` derived from `pgaCollectionFactory`)

**Naming Conventions**:
- `foo` = object of type Foo
- `fooFactory` = creates foos
- `fooCollection` = collection of foos
- `fooCollectionFactory` = creates a fooCollection
- `fooObject` = object residing under/in foo
- `fooObjCollection` = collection of fooObjects

### Directory Structure

```
pgadmin/
├── agent/          # pgAgent job scheduler support
├── ctl/            # Custom wxWidgets controls
├── db/             # Database connection layer (pgConn, pgSet)
├── dd/             # Database Designer
├── debugger/       # PL/pgSQL debugger
├── dlg/            # Dialog classes (properties, wizards)
├── frm/            # Main frames and windows (frmMain, frmQuery)
├── gqb/            # Graphical Query Builder
├── hotdraw/        # Drawing framework for Database Designer
├── include/        # Header files (organized by component)
├── ogl/            # Object Graphics Library
├── pgscript/       # pgScript scripting language
├── schema/         # Database object classes (pgTable, pgView, etc.)
├── slony/          # Slony-I replication support
├── ui/             # XRC UI resource files
└── utils/          # Utility classes
```

### Database Connection Layer

- **pgConn**: Main PostgreSQL connection class (wraps libpq)
- **pgSet**: Result set class for queries
- **pgQueryThread**: Background query execution
- Connection establishment handles SSL modes, SSH tunneling (if compiled with OpenSSL/libgcrypt)

### Schema Objects

All PostgreSQL database objects are represented by classes in `pgadmin/schema/`:
- Server objects: `pgServer`, `pgDatabase`, `pgTablespace`, `pgRole`
- Schema objects: `pgSchema`, `pgTable`, `pgView`, `pgFunction`, `pgSequence`, etc.
- Constraints: `pgCheck`, `pgForeignKey`, `pgIndexConstraint`
- Each object class has a corresponding factory registered in `frmMain::CreateMenus()`

### UI Framework

- **frmMain**: Main application window with object browser tree
- **frmQuery**: SQL query editor
- **frmEditGrid**: Edit table data in grid
- **frmConfig**: Configuration file editor (postgresql.conf, pg_hba.conf, pg_ident.conf)
- Dialog classes (`dlg*`) provide property editors for database objects
- Custom controls (`ctl*`) extend wxWidgets with specialized widgets

## Adding New Features

### Adding Actions to Main Window

1. Create the `frmXXX` class for the new function
2. Create an `actionFactory` (or `contextActionFactory` for context menus) derived factory
3. Register it in `frmMain::CreateMenus()` - never modify `menu.h` directly
4. Implement `CheckEnable()` to check if action applies to current object
5. Implement `StartDialog()` to bring up the dialog

See `frmGrantWizard` or `frmEditGrid` as simple examples.

### Adding Objects to Object Tree

1. Implement the class with proper hierarchy (see `pgCast` and `dlgCast` as examples)
2. Instantiate a collection in the parent `pgXXX` object where it should appear
3. Register the factory in the appropriate location

## PostgreSQL Version Compatibility

Recent changes adapted the code for PostgreSQL internal changes through version 19:

- **No more `relhasoids`** in `pg_class`
- **Sequence changes** (PG 11+): No more `cache_value`, `is_cycled`, `is_called` in sequence objects
- **No more `adsrc`** in `pg_attrdef`: Use `pg_catalog.pg_get_expr(adbin, adrelid)` instead
- **Declarative Table Partitioning**: Full DDL support
- **No more `datlastsysoid`** in `pg_database`
- **`pg_available_extensions()` gained a `location` column** (PG 19): join the `pg_available_extensions` view rather than renaming the function's columns positionally

When adding support for new PostgreSQL versions, check `pgadmin/utils/pgfeatures.h` for version detection and feature flags.

## Coding Standards

- Use `./enforce-style.sh` or `make style` to apply astyle formatting
- Follow the existing naming conventions and patterns
- All new code should maintain consistency with the established architecture
- Database operations should use the `pgConn` and `pgSet` classes
- UI code should follow the factory pattern for object creation and management

## Development Workflow

1. Make changes to source files
2. Run `make style` to enforce coding style
3. Build with `make -j8`
4. Test changes
5. The build system uses automake with modular makefiles (`module.mk` in each subdirectory)

## Visual Studio Build

The Windows build uses MSBuild with:
- Solution file: `pgAdmin3.sln`
- Project properties: `pgAdmin3.props`
- Build targets: `pgAdmin3.targets`
- Resource file: `pgAdmin3.rc`

Dependencies are managed through environment variables (`%WXWIN%`, `%PGDIR%`, `%LIBSSH2DIR%`).

### CI/CD Considerations

The MSBuild workflow (`.github/workflows/msbuild.yml`) builds x64 Release and Debug. It builds only the `pgAdmin3` project target, not the entire solution, because the solution's Installer project expects Visual C++ merge modules that CI does not have:

```
msbuild /m /p:Configuration=Release /p:Platform=x64 /t:pgAdmin3 pgAdmin3.sln
```

The x64 Release job then stages a portable folder and builds the MSI with `pkg\win32\Make.bat ... x64`, which ships the VC++ runtime app-locally instead of using merge modules. The MSI takes its version from `VERSION_NUM` in `pgadmin/include/version.h` and replaces an older installed version.

Pushing a tag (such as `v1.23.4`) runs the release jobs: Windows (x64 MSI and portable zip), Ubuntu (Debian packages) and macOS (arm64 disk image) attach their files to the GitHub release.

## Image Resources

PNG images in `pgadmin/include/images/` are converted to embeddable C format using the `xtra/png2c/png2c` tool during build. The Makefile automatically generates `.pngc` files from `.png` sources.

## Internationalization

- Translation files in `i18n/` directory (47 language directories)
- POT files: `pgadmin3.pot`, `pgadmin3-release.pot`
- Language files: `languages.po`, `languages.hwx`
- String extraction: Use `./stringextract` script
- String merging: Use `./stringmerge` script
