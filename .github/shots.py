# 画面の写真を小さくして、注釈に文字で載せる (一時の枝だけ)。
import base64, glob, json, os, subprocess, sys
if sys.argv[1] == "make":
    names = {}
    for t in json.load(open("shots/manifest.json")):
        for a in t.get("attachments", []):
            names[a["exportedFileName"]] = a.get("suggestedHumanReadableName", "")
    for f, n in names.items():
        if n[:1].isdigit():
            out = "small/" + n.split("_")[0].replace(" ", "-") + ".jpg"
            subprocess.run(["sips", "-Z", "1180", "-s", "format", "jpeg", "-s", "formatOptions", "50", "shots/" + f, "--out", out], check=True, capture_output=True)
            print(out, os.path.getsize(out))
else:
    parts = []
    for f in sorted(glob.glob("small/*.jpg")):
        b = base64.b64encode(open(f, "rb").read()).decode()
        c = [b[i:i + 45000] for i in range(0, len(b), 45000)]
        parts += [f"IMG|{os.path.basename(f)}|{i}|{len(c)}|{x}" for i, x in enumerate(c)]
    k = int(sys.argv[2])
    for i, p in enumerate(parts[k * 16:k * 16 + 16]):
        print(("::notice::" if i < 8 else "::warning::") + p)
