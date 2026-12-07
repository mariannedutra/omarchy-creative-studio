"""Creative Studio — Manim templates (lessons and technical explainers).

Render (in the Manim folder):
    uv run manim -qh scenes.py BubbleSort                 # 1920x1080 60fps
    uv run manim -r 1080,1920 --fps 30 scenes.py SqlJoin  # vertical (Shorts/Reels)
    uv run manim -r 1080,1080 --fps 30 scenes.py Architecture
    uv run manim -qk scenes.py CodeWalkthrough            # 4K
    uv run manim -qh -t --format mov scenes.py BubbleSort # transparent background (QuickTime RLE → convert to ProRes 4444)

Edit the data at the top of each class. No LaTeX: only Text/Code (Pango), so no TeX install is needed.
"""
from manim import *

# BRAND
BG = "#0b0d12"
INK = "#f4f5f8"
MUTED = "#9aa3b5"
ACCENT = "#7c5cff"
ACCENT2 = "#22d3a6"
WARN = "#f5a524"
FONT = "Roboto"
MONO = "JetBrainsMono NF"

config.background_color = BG

# Manim keeps a 16:9 frame (14.2 x 8) even with a vertical/square -r: fit it to the pixel aspect ratio.
if config.pixel_height > config.pixel_width:
    config.frame_width = 8.0
    config.frame_height = 8.0 * config.pixel_height / config.pixel_width
else:
    config.frame_height = 8.0
    config.frame_width = 8.0 * config.pixel_width / config.pixel_height


def fit(mob, margin=0.9):
    """Scale the object to fit the frame, whatever the format."""
    w = config.frame_width * margin
    h = config.frame_height * margin
    if mob.width > w:
        mob.scale_to_fit_width(w)
    if mob.height > h:
        mob.scale_to_fit_height(h)
    return mob


def title(text):
    t = Text(text, font=FONT, weight=BOLD, color=INK).scale(0.8)
    fit(t, 0.85)
    return t.to_edge(UP, buff=0.5)


class BubbleSort(Scene):
    """Visual algorithm explainer: bubble sort step by step."""
    DATA = [5, 2, 8, 1, 9, 3]

    def construct(self):
        head = title("Bubble Sort")
        self.play(Write(head))
        values = list(self.DATA)
        bars = VGroup()
        for v in values:
            rect = Rectangle(width=0.8, height=v * 0.45, fill_color=ACCENT, fill_opacity=1, stroke_width=0)
            lbl = Text(str(v), font=FONT, color=INK).scale(0.5).next_to(rect, DOWN, buff=0.15)
            bars.add(VGroup(rect, lbl))
        bars.arrange(RIGHT, buff=0.35, aligned_edge=DOWN)
        fit(bars, 0.8).next_to(head, DOWN, buff=0.8)
        self.play(LaggedStart(*[GrowFromEdge(b, DOWN) for b in bars], lag_ratio=0.1))
        status = Text("", font=FONT, color=MUTED).scale(0.45)

        n = len(values)
        for i in range(n):
            for j in range(n - i - 1):
                a, b = bars[j], bars[j + 1]
                self.play(a[0].animate.set_fill(WARN), b[0].animate.set_fill(WARN), run_time=0.25)
                if values[j] > values[j + 1]:
                    new_status = Text(f"{values[j]} > {values[j+1]}: swap", font=FONT, color=WARN).scale(0.45)
                    new_status.to_edge(DOWN, buff=0.6)
                    pa, pb = a.get_bottom(), b.get_bottom()
                    self.play(Transform(status, new_status), a.animate.move_to(pb, aligned_edge=DOWN),
                              b.animate.move_to(pa, aligned_edge=DOWN), run_time=0.45)
                    bars[j], bars[j + 1] = b, a
                    values[j], values[j + 1] = values[j + 1], values[j]
                self.play(bars[j][0].animate.set_fill(ACCENT), bars[j + 1][0].animate.set_fill(ACCENT), run_time=0.15)
            self.play(bars[n - i - 1][0].animate.set_fill(ACCENT2), run_time=0.2)
        done = Text("Sorted! O(n²) comparisons", font=FONT, color=ACCENT2).scale(0.5).to_edge(DOWN, buff=0.6)
        self.play(Transform(status, done))
        self.wait(1)


class SqlJoin(Scene):
    """SQL query explainer: INNER JOIN between two tables."""
    QUERY = "SELECT c.name, o.total\nFROM customers c\nJOIN orders o ON o.customer_id = c.id;"
    CUSTOMERS = [("1", "Ana"), ("2", "Bruno"), ("3", "Carla")]
    ORDERS = [("10", "1", "120"), ("11", "3", "80"), ("12", "1", "45")]

    def table(self, name, header, rows, color):
        cells = [[Text(h, font=MONO, color=color, weight=BOLD).scale(0.38) for h in header]]
        cells += [[Text(c, font=MONO, color=INK).scale(0.38) for c in r] for r in rows]
        grid = VGroup(*[VGroup(*row).arrange(RIGHT, buff=0.5) for row in cells])
        for row in grid:  # align columns
            for k, cell in enumerate(row):
                cell.move_to([grid[0][k].get_x(), row.get_y(), 0])
        grid.arrange(DOWN, buff=0.28, aligned_edge=LEFT)
        box = SurroundingRectangle(grid, color=color, buff=0.25, corner_radius=0.12)
        lbl = Text(name, font=FONT, color=color, weight=BOLD).scale(0.45).next_to(box, UP, buff=0.15)
        return VGroup(box, grid, lbl), grid

    def construct(self):
        portrait = config.frame_height > config.frame_width
        head = title("SQL: INNER JOIN")
        code = Code(code_string=self.QUERY, language="sql", background="rectangle",
                    formatter_style="monokai", add_line_numbers=False, paragraph_config={"font": MONO})
        fit(code, 0.85 if portrait else 0.6)
        t1, g1 = self.table("customers", ["id", "name"], self.CUSTOMERS, ACCENT)
        t2, g2 = self.table("orders", ["id", "customer_id", "total"], self.ORDERS, ACCENT2)
        tables = VGroup(t1, t2).arrange(DOWN if portrait else RIGHT, buff=0.8)
        layout = VGroup(code, tables).arrange(DOWN, buff=0.6)
        fit(layout, 0.82).next_to(head, DOWN, buff=0.4)
        self.play(Write(head))
        self.play(FadeIn(code, shift=UP * 0.2))
        self.play(FadeIn(t1), FadeIn(t2))
        cli_ids = {r[0]: i + 1 for i, r in enumerate(self.CUSTOMERS)}
        result = []
        for k, (pid, cid, total) in enumerate(self.ORDERS, start=1):
            ci = cli_ids[cid]
            hl1 = SurroundingRectangle(g1[ci], color=WARN, buff=0.08)
            hl2 = SurroundingRectangle(g2[k], color=WARN, buff=0.08)
            line = Line(hl2.get_left() if not portrait else hl2.get_top(),
                        hl1.get_right() if not portrait else hl1.get_bottom(), color=WARN)
            self.play(Create(hl1), Create(hl2), Create(line), run_time=0.5)
            result.append((self.CUSTOMERS[ci - 1][1], total))
            self.play(FadeOut(hl1, hl2, line), run_time=0.3)
        res, _ = self.table("result", ["name", "total"], result, WARN)
        fit(res, 0.6)
        self.play(FadeOut(tables), FadeIn(res.move_to(tables)))
        self.wait(1.5)


class Architecture(Scene):
    """Software architecture diagram: boxes, arrows and a request flow."""
    NODES = {  # name: (label, grid position)
        "client": ("Client", (-4, 0)),
        "api": ("API Gateway", (-1.3, 0)),
        "svc": ("Service", (1.3, 1.3)),
        "worker": ("Worker", (1.3, -1.3)),
        "db": ("PostgreSQL", (4, 1.3)),
        "queue": ("Queue", (4, -1.3)),
    }
    EDGES = [("client", "api"), ("api", "svc"), ("api", "worker"), ("svc", "db"), ("worker", "queue")]
    FLOW = ["client", "api", "svc", "db"]

    def construct(self):
        portrait = config.frame_height > config.frame_width
        head = title("Architecture")
        boxes = {}
        for key, (label, (x, y)) in self.NODES.items():
            if portrait:
                x, y = y * 1.6, -x * 0.9  # rotate the diagram to fit vertical formats
            t = Text(label, font=FONT, color=INK).scale(0.42)
            box = RoundedRectangle(width=t.width + 0.6, height=0.9, corner_radius=0.18, color=ACCENT,
                                   fill_color=BG, fill_opacity=1).move_to([x, y, 0])
            t.move_to(box)
            boxes[key] = VGroup(box, t)
        diagram = VGroup(*boxes.values())
        arrows = VGroup(*[Arrow(boxes[a].get_center(), boxes[b].get_center(), buff=0.55, color=MUTED,
                                stroke_width=3, max_tip_length_to_length_ratio=0.12) for a, b in self.EDGES])
        whole = VGroup(arrows, diagram)
        fit(whole, 0.8).next_to(head, DOWN, buff=0.5)
        self.play(Write(head))
        self.play(LaggedStart(*[FadeIn(b, scale=0.8) for b in diagram], lag_ratio=0.15))
        self.play(LaggedStart(*[GrowArrow(a) for a in arrows], lag_ratio=0.15))
        dot = Dot(color=ACCENT2, radius=0.12).move_to(boxes[self.FLOW[0]])
        self.play(FadeIn(dot))
        for a, b in zip(self.FLOW, self.FLOW[1:]):
            self.play(boxes[b][0].animate.set_stroke(ACCENT2), dot.animate.move_to(boxes[b]), run_time=0.7)
        self.play(FadeOut(dot))
        self.wait(1)


class CodeWalkthrough(Scene):
    """Code walkthrough: highlights line by line with notes."""
    CODE = '''def fibonacci(n):
    if n < 2:
        return n
    a, b = 0, 1
    for _ in range(n - 1):
        a, b = b, a + b
    return b'''
    NOTES = {1: "base case", 2: "returns 0 or 1", 3: "two accumulators", 5: "step the sequence", 6: "result"}

    def construct(self):
        head = title("Iterative Fibonacci")
        code = Code(code_string=self.CODE, language="python", background="rectangle",
                    formatter_style="monokai", paragraph_config={"font": MONO})
        fit(code, 0.75).next_to(head, DOWN, buff=0.5)
        self.play(Write(head))
        self.play(FadeIn(code, shift=UP * 0.2))
        lines = code.code_lines
        hl = None
        note = None
        for idx, text in self.NOTES.items():
            box = SurroundingRectangle(lines[idx], color=ACCENT2, buff=0.06)
            n = Text(text, font=FONT, color=ACCENT2).scale(0.45).to_edge(DOWN, buff=0.6)
            if hl is None:
                self.play(Create(box), FadeIn(n))
            else:
                self.play(Transform(hl, box), Transform(note, n))
                box, n = hl, note
            hl, note = box, n
            self.wait(0.6)
        self.wait(1)
