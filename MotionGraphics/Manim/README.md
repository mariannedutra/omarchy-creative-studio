# Manim CE — animated lessons

`uv` with a local `.venv` (Manim 0.22.1). Scenes in `scenes.py`: BubbleSort, SqlJoin, Architecture, CodeWalkthrough.

```bash
uv run manim -qh scenes.py BubbleSort                       # 1080p60
uv run manim -r 1080,1920 --fps 30 scenes.py SqlJoin        # vertical
uv run manim -qh -t --format mov scenes.py CodeWalkthrough  # transparent (QuickTime RLE → convert to ProRes 4444)
```
The top of `scenes.py` fixes Manim's frame for vertical and square formats (without it the content comes out tiny).
No LaTeX: use `Text` and `Code`. For formulas, install `texlive-basic texlive-latexextra` (pacman, ~1 GB) first.
