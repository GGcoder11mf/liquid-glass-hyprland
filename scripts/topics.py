#!/usr/bin/env python3
"""What a web page is about. stdin: one "host<TAB>title" per line; stdout: one topic (or an empty line) for each.
A small sentence model compares the title with a few descriptions of every topic. It runs on this computer, for a moment."""
import os, re, sys, unicodedata
import numpy as np, onnxruntime as ort
D = os.path.expanduser("~/.local/share/macos-rice/models/")
TOPICS = {
    "Coding": ["programming tutorial and source code", "software library documentation and API reference", "how to fix an error in Python or JavaScript", "HTML and CSS layout", "Rust, Go or C++ standard library function", "Linux command line and configuration", "GitHub repository"],
    "Shopping": ["buy online, price and delivery", "product page, add to cart", "best deals and discounts", "laptop or phone for sale", "clothes and shoes shop"],
    "News": ["breaking news and politics", "world news today", "parliament or senate passes a bill", "newspaper article about the government", "election results"],
    "Travel": ["hotels and flights", "things to do in a city", "train tickets and timetable", "holiday itinerary and visa", "map and directions"],
    "Food": ["easy dinner recipe", "how to cook chicken", "best restaurants near me", "baking a cake"],
    "Money": ["bank account and credit card", "stock market index closes higher", "shares price today", "income tax return", "mutual funds and investing", "cryptocurrency price"],
    "Health": ["pain, causes, symptoms and treatment", "workout and exercise plan", "healthy diet and vitamins", "doctor appointment and hospital"],
    "Sport": ["cricket match live score", "football league table and results", "NBA basketball highlights", "Formula 1 race"],
    "Games": ["video game guide and walkthrough", "best builds for a character in a game", "PC game release and patch notes", "game mods download"],
    "Films & TV": ["watch movie online, cast and reviews", "TV series season recap, what happened in the episode", "anime season review", "film trailer"],
    "Music": ["song lyrics", "album review and playlist", "guitar chords and tabs", "concert tickets of a band"],
    "Learning": ["online course and lectures", "maths exercise explained", "exam preparation and syllabus", "university admission", "learn a language"],
    "Science": ["scientific research paper", "astronomy and physics explained", "encyclopedia article about history", "biology of animals"],
    "Jobs": ["job openings and hiring", "resume and interview questions", "senior engineer, remote position at a company"],
    "Design": ["free fonts and icons", "colour palettes", "user interface design inspiration", "logo and graphic design", "desktop wallpapers"],
    "AI": ["chat with an AI assistant", "large language model release", "generate images with AI", "machine learning model on Hugging Face"],
    "Home": ["furniture and interior decoration", "gardening, house plants and their leaves", "DIY home repair", "apartments for rent and real estate"],
    "Tech": ["smartphone review and comparison", "best graphics card benchmark", "new gadget announced", "headphones or monitor review"],
}
class Words:                                                 # BERT's word pieces
    def __init__(s, f): s.v = {w.rstrip("\n"): i for i, w in enumerate(open(f, encoding="utf8"))}
    def __call__(s, t):
        t = "".join(c for c in unicodedata.normalize("NFD", t.lower()) if unicodedata.category(c) != "Mn"); out = [101]
        for w in re.findall(r"\w+|[^\w\s]", t)[:48]:
            a, ids = 0, []
            while a < len(w):
                for b in range(len(w), a, -1):
                    i = s.v.get(("##" if a else "") + w[a:b])
                    if i is not None: ids.append(i); a = b; break
                else: ids = [100]; break
            out += ids
        return out[:63] + [102]
def main():
    o = ort.SessionOptions(); o.intra_op_num_threads = 2; o.log_severity_level = 3
    m, words = ort.InferenceSession(D + "topics.onnx", o, providers=["CPUExecutionProvider"]), Words(D + "topics-vocab.txt")
    def embed(l):
        t = [words(x) for x in l]; n = max(map(len, t)); a = np.array([x + [0] * (n - len(x)) for x in t], np.int64); k = (a != 0).astype(np.int64)
        h = m.run(None, {"input_ids": a, "attention_mask": k, "token_type_ids": np.zeros_like(a)})[0]
        e = (h * k[..., None]).sum(1) / k.sum(1)[:, None]; return e / np.linalg.norm(e, axis=1, keepdims=True)
    names = [n for n, d in TOPICS.items() for _ in d]; ref = embed([x for d in TOPICS.values() for x in d])
    rows = [l.rstrip("\n").split("\t", 1) for l in sys.stdin][:200]; debug = "-v" in sys.argv
    if not rows: return
    # the site's own name says something too, but the title counts
    e = embed([(r[1] if len(r) > 1 else "") or r[0] for r in rows]); sim = e @ ref.T
    for r, s in zip(rows, sim):
        best = {}
        for n, v in zip(names, s): best[n] = max(best.get(n, -1), float(v))
        l = sorted(best.items(), key=lambda x: -x[1]); sure = len(re.findall(r"\w+", r[-1])) >= 3 and l[0][1] >= 0.29 and l[0][1] - l[1][1] >= 0.06
        print((l[0][0] if sure else "") + (f"\t{l[0][0]} {l[0][1]:.2f}, {l[1][0]} {l[1][1]:.2f}\t{r[-1]}" if debug else ""))
main()
