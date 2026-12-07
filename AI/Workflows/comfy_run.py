#!/usr/bin/env python3
"""comfy_run.py — run the studio's workflows on the local ComfyUI (127.0.0.1) without opening its UI.

  comfy-run.sh t2i  "prompt" [--w 1344 --h 768] [--seed N] [--steps 8] [--n 1] [--out DIR]
  comfy-run.sh edit "instruction" --ref img1.png [--ref img2.png] [--w --h] [--seed N] [--n 1]
  comfy-run.sh rmbg <image...> [--out DIR]                 → PNG with alpha
  comfy-run.sh export-api <t2i|edit|rmbg> [file.json]     → save the graph in API format

The graphs only use ComfyUI 0.47 built-in nodes, built from the official templates
(image_z_image_turbo_int8, image_flux2_klein_image_edit_4b_distilled, utility_birefnet_remove_background).
Default output: ~/CreativeStudio/AI/Outputs/cs/<task>_NNNNN_.png (ComfyUI numbers them; never overwrites).
--out DIR copies to another folder (also without overwriting).
If ComfyUI is not running, it is started first (and left running: comfyui.sh stop frees the VRAM).
"""
import argparse, json, os, random, shutil, subprocess, sys, time, urllib.request, uuid
from pathlib import Path

HOST = "http://127.0.0.1:8188"
CS = Path(os.environ.get("CREATIVE_STUDIO_DIR", Path.home() / "CreativeStudio"))
OUT = CS / "AI/Outputs"

M = {  # files from the catalog (manage-models.sh)
    "zimage_unet": "z_image_turbo_int8_convrot.safetensors",
    "qwen": "qwen_3_4b_fp8_mixed.safetensors",
    "zimage_vae": "ae.safetensors",
    "klein_unet": "flux-2-klein-4b-fp8.safetensors",
    "flux2_vae": "flux2-vae.safetensors",
    "birefnet": "birefnet.safetensors",
}


def g_t2i(prompt, w=1344, h=768, seed=0, steps=8, n=1, prefix="cs/t2i"):
    # = template oficial image_z_image_turbo_int8 (achatado)
    return {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": M["zimage_unet"], "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": M["qwen"], "type": "lumina2", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": M["zimage_vae"]}},
        "4": {"class_type": "ModelSamplingAuraFlow", "inputs": {"model": ["1", 0], "shift": 3}},
        "5": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["2", 0]}},
        "6": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["5", 0]}},
        "7": {"class_type": "EmptySD3LatentImage", "inputs": {"width": w, "height": h, "batch_size": n}},
        "8": {"class_type": "KSampler", "inputs": {"model": ["4", 0], "seed": seed, "steps": steps, "cfg": 1,
              "sampler_name": "res_multistep", "scheduler": "simple", "positive": ["5", 0], "negative": ["6", 0],
              "latent_image": ["7", 0], "denoise": 1}},
        "9": {"class_type": "VAEDecode", "inputs": {"samples": ["8", 0], "vae": ["3", 0]}},
        "10": {"class_type": "SaveImage", "inputs": {"images": ["9", 0], "filename_prefix": prefix}},
    }


def g_edit(prompt, refs, w=None, h=None, seed=0, steps=4, prefix="cs/edit", n=1):
    # = official template image_flux2_klein_image_edit_4b_distilled (flattened; 1+ chained references)
    g = {
        "1": {"class_type": "UNETLoader", "inputs": {"unet_name": M["klein_unet"], "weight_dtype": "default"}},
        "2": {"class_type": "CLIPLoader", "inputs": {"clip_name": M["qwen"], "type": "flux2", "device": "default"}},
        "3": {"class_type": "VAELoader", "inputs": {"vae_name": M["flux2_vae"]}},
        "4": {"class_type": "CLIPTextEncode", "inputs": {"text": prompt, "clip": ["2", 0]}},
        "5": {"class_type": "ConditioningZeroOut", "inputs": {"conditioning": ["4", 0]}},
    }
    pos, neg = ["4", 0], ["5", 0]
    for i, name in enumerate(refs):
        b = 100 + i * 10
        g[f"{b}"] = {"class_type": "LoadImage", "inputs": {"image": name}}
        g[f"{b+1}"] = {"class_type": "ImageScaleToTotalPixels", "inputs": {"image": [f"{b}", 0], "upscale_method": "nearest-exact", "megapixels": 1, "resolution_steps": 1}}
        g[f"{b+2}"] = {"class_type": "VAEEncode", "inputs": {"pixels": [f"{b+1}", 0], "vae": ["3", 0]}}
        g[f"{b+3}"] = {"class_type": "ReferenceLatent", "inputs": {"conditioning": pos, "latent": [f"{b+2}", 0]}}
        g[f"{b+4}"] = {"class_type": "ReferenceLatent", "inputs": {"conditioning": neg, "latent": [f"{b+2}", 0]}}
        pos, neg = [f"{b+3}", 0], [f"{b+4}", 0]
    if w and h:
        W, H = w, h
    else:  # size of the 1st reference (as in the template)
        g["20"] = {"class_type": "GetImageSize", "inputs": {"image": ["101", 0]}}
        W, H = ["20", 0], ["20", 1]
    g.update({
        "21": {"class_type": "EmptyFlux2LatentImage", "inputs": {"width": W, "height": H, "batch_size": n}},
        "22": {"class_type": "Flux2Scheduler", "inputs": {"steps": steps, "width": W, "height": H}},
        "23": {"class_type": "RandomNoise", "inputs": {"noise_seed": seed}},
        "24": {"class_type": "KSamplerSelect", "inputs": {"sampler_name": "euler"}},
        "25": {"class_type": "CFGGuider", "inputs": {"model": ["1", 0], "positive": pos, "negative": neg, "cfg": 1}},
        "26": {"class_type": "SamplerCustomAdvanced", "inputs": {"noise": ["23", 0], "guider": ["25", 0], "sampler": ["24", 0], "sigmas": ["22", 0], "latent_image": ["21", 0]}},
        "27": {"class_type": "VAEDecode", "inputs": {"samples": ["26", 0], "vae": ["3", 0]}},
        "28": {"class_type": "SaveImage", "inputs": {"images": ["27", 0], "filename_prefix": prefix}},
    })
    return g


def g_rmbg(name, prefix="cs/rmbg"):
    # = official template utility_birefnet_remove_background (JoinImageWithAlpha inverts the mask, hence InvertMask)
    return {
        "1": {"class_type": "LoadImage", "inputs": {"image": name}},
        "2": {"class_type": "LoadBackgroundRemovalModel", "inputs": {"bg_removal_name": M["birefnet"]}},
        "3": {"class_type": "RemoveBackground", "inputs": {"bg_removal_model": ["2", 0], "image": ["1", 0]}},
        "4": {"class_type": "InvertMask", "inputs": {"mask": ["3", 0]}},
        "5": {"class_type": "JoinImageWithAlpha", "inputs": {"image": ["1", 0], "alpha": ["4", 0]}},
        "6": {"class_type": "SaveImage", "inputs": {"images": ["5", 0], "filename_prefix": prefix}},
    }


def api(path, data=None, ctype="application/json"):
    req = urllib.request.Request(HOST + path, data=data, headers={"Content-Type": ctype} if data else {})
    return json.loads(urllib.request.urlopen(req, timeout=60).read() or b"{}")


def ensure_server():
    try:
        api("/system_stats")
    except Exception:
        print("… starting ComfyUI (127.0.0.1)", file=sys.stderr)
        subprocess.run([str(CS / "Scripts/comfyui.sh"), "start"], check=True, stdout=sys.stderr)


def upload(p):
    p = Path(p).expanduser().resolve()
    if not p.is_file(): sys.exit(f"✘ not found: {p}")
    b = "----cs" + uuid.uuid4().hex
    body = (f"--{b}\r\nContent-Disposition: form-data; name=\"image\"; filename=\"{p.name}\"\r\n"
            f"Content-Type: application/octet-stream\r\n\r\n").encode() + p.read_bytes() + \
           f"\r\n--{b}\r\nContent-Disposition: form-data; name=\"subfolder\"\r\n\r\ncs\r\n--{b}--\r\n".encode()
    r = api("/upload/image", body, f"multipart/form-data; boundary={b}")
    return f"{r['subfolder']}/{r['name']}" if r.get("subfolder") else r["name"]


def run(graph, out_dir):
    cid = uuid.uuid4().hex
    r = api("/prompt", json.dumps({"prompt": graph, "client_id": cid}).encode())
    if r.get("node_errors"): sys.exit("✘ " + json.dumps(r["node_errors"], ensure_ascii=False)[:800])
    pid, t0 = r["prompt_id"], time.time()
    while True:
        h = api(f"/history/{pid}")
        if pid in h:
            st = h[pid].get("status", {})
            if st.get("status_str") == "error":
                msgs = [m for m in st.get("messages", []) if m[0] == "execution_error"]
                sys.exit("✘ error: " + json.dumps(msgs, ensure_ascii=False)[:1500])
            if st.get("completed"): break
        time.sleep(0.5)
    files = []
    if out_dir: out_dir.mkdir(parents=True, exist_ok=True)
    for node in h[pid]["outputs"].values():
        for im in node.get("images", []):
            if im.get("type") != "output": continue
            src = OUT / im.get("subfolder", "") / im["filename"]
            if not out_dir:
                files.append(str(src)); continue
            dst = out_dir / im["filename"]
            if src.resolve() != dst.resolve():
                n = 2
                while dst.exists(): dst = out_dir / f"{Path(im['filename']).stem}-{n}.png"; n += 1
                shutil.copy2(src, dst)
            files.append(str(dst))
    return {"prompt_id": pid, "seconds": round(time.time() - t0, 1), "files": files}


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("task", choices=["t2i", "edit", "rmbg", "export-api"])
    ap.add_argument("args", nargs="*")
    ap.add_argument("--ref", action="append", default=[])
    ap.add_argument("--w", type=int); ap.add_argument("--h", type=int)
    ap.add_argument("--seed", type=int); ap.add_argument("--steps", type=int); ap.add_argument("--n", type=int, default=1)
    ap.add_argument("--out", type=Path)
    a = ap.parse_args()
    seed = a.seed if a.seed is not None else random.randint(0, 2**48)

    if a.task == "export-api":
        kind = a.args[0] if a.args else "t2i"
        g = {"t2i": lambda: g_t2i("PROMPT"), "edit": lambda: g_edit("INSTRUCTION", ["cs/ref1.png"]),
             "rmbg": lambda: g_rmbg("cs/imagem.png")}[kind]()
        txt = json.dumps(g, indent=1, ensure_ascii=False)
        (Path(a.args[1]).write_text(txt) if len(a.args) > 1 else print(txt)); return

    ensure_server()
    out = a.out  # default: ComfyUI's own file in AI/Outputs/cs/
    if a.task == "t2i":
        if not a.args: sys.exit("usage: t2i \"prompt\"")
        res = run(g_t2i(" ".join(a.args), a.w or 1344, a.h or 768, seed, a.steps or 8, a.n), out)
    elif a.task == "edit":
        if not a.args or not a.ref: sys.exit("usage: edit \"instruction\" --ref image.png [--ref another.png]")
        refs = [upload(r) for r in a.ref]
        res = run(g_edit(" ".join(a.args), refs, a.w, a.h, seed, a.steps or 4, n=a.n), out)
    else:
        if not a.args: sys.exit("usage: rmbg <image...>")
        res = {"files": [], "seconds": 0}
        for p in a.args:
            r = run(g_rmbg(upload(p)), out); res["files"] += r["files"]; res["seconds"] += r["seconds"]
    res["seed"] = seed
    print(json.dumps(res, ensure_ascii=False))


if __name__ == "__main__":
    main()
