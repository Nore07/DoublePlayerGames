"""Build the local network adapter with JDK 17 and the Godot Android template."""
import argparse
import io
from pathlib import Path
import subprocess
import tempfile
import zipfile

HERE = Path(__file__).resolve().parent
PLUGIN = HERE.parent / "client" / "addons" / "lan_networks" / "lan-networks.aar"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("template", type=Path, help="Godot 4.8 android_source.zip")
    parser.add_argument("--javac", default="javac")
    parser.add_argument("--java", default="java")
    args = parser.parse_args()
    with tempfile.TemporaryDirectory() as temp:
        work = Path(temp)
        classes = work / "classes"
        classes.mkdir()
        api = work / "godot.jar"
        with zipfile.ZipFile(args.template) as template:
            godot = template.read("libs/debug/godot-lib.template_debug.aar")
        with zipfile.ZipFile(io.BytesIO(godot)) as aar:
            api.write_bytes(aar.read("classes.jar"))
        sources = sorted((HERE / "src").glob("*.java"))
        subprocess.run([args.javac, "--release", "17", "-encoding", "UTF-8", "-cp", api,
                        "-d", classes, *sources, HERE / "tests" / "LanLinksTest.java"], check=True)
        subprocess.run([args.java, "-cp", classes, "io.github.nore07.doubleplayergames.lan.LanLinksTest"],
                       check=True)
        jar = work / "classes.jar"
        with zipfile.ZipFile(jar, "w") as library:
            for entry in sorted(classes.rglob("*.class")):
                if entry.name != "LanLinksTest.class":
                    library.write(entry, entry.relative_to(classes).as_posix())
        with zipfile.ZipFile(PLUGIN, "w", compression=zipfile.ZIP_DEFLATED) as archive:
            archive.write(jar, "classes.jar")
            archive.write(HERE / "AndroidManifest.xml", "AndroidManifest.xml")
    print(PLUGIN)


if __name__ == "__main__":
    main()
