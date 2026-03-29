"""Generate a k=3 Sierpinski triangle SVG matching the SwiftUI SierpinskiTriangleView effects."""
import math

SIZE = 800
PAD = 40
INDIGO = (75, 50, 220)

def mid(a, b):
    return ((a[0]+b[0])/2, (a[1]+b[1])/2)

def sierpinski_triangles(top, bl, br, k):
    if k == 0:
        return [(top, bl, br)]
    ml = mid(top, bl)
    mr = mid(top, br)
    mb = mid(bl, br)
    return (sierpinski_triangles(top, ml, mr, k-1) +
            sierpinski_triangles(mr, mb, br, k-1) +
            sierpinski_triangles(ml, bl, mb, k-1))

side = SIZE - 2 * PAD
tri_h = side * math.sqrt(3) / 2
W = SIZE
H = tri_h + 2 * PAD

cx = W / 2
top = (cx, PAD)
bl = (cx - side/2, PAD + tri_h)
br = (cx + side/2, PAD + tri_h)

tris = sierpinski_triangles(top, bl, br, 3)

ml = mid(top, bl)
mr = mid(top, br)
mb = mid(bl, br)

def pts(vertices):
    return " ".join(f"{v[0]:.2f},{v[1]:.2f}" for v in vertices)

def rgba(r, g, b, a=1.0):
    return f"rgba({r},{g},{b},{a})"

svg_parts = []
svg_parts.append(f'''<svg xmlns="http://www.w3.org/2000/svg" width="{W:.0f}" height="{H:.0f}" viewBox="0 0 {W:.0f} {H:.0f}">
<defs>
  <linearGradient id="triGrad" x1="0" y1="{top[1]}" x2="0" y2="{bl[1]}" gradientUnits="userSpaceOnUse">
    <stop offset="0%" stop-color="rgb(80,50,230)" stop-opacity="1"/>
    <stop offset="50%" stop-color="rgb(50,30,180)" stop-opacity="1"/>
    <stop offset="100%" stop-color="rgb(10,12,80)" stop-opacity="1"/>
  </linearGradient>
</defs>
<g>
  <!-- Outer triangle outline -->
  <polygon points="{pts([top, br, bl])}" fill="none"
    stroke="{rgba(*INDIGO)}" stroke-opacity="0.5" stroke-width="3"/>
  <!-- Middle inverted triangle outline -->
  <polygon points="{pts([ml, mr, mb])}" fill="none"
    stroke="{rgba(*INDIGO)}" stroke-opacity="0.35" stroke-width="2"/>
''')

for t in tris:
    p = pts(t)
    svg_parts.append(f'  <polygon points="{p}" fill="url(#triGrad)" stroke="rgb(180,170,255)" stroke-opacity="0.7" stroke-width="1.5"/>')

svg_parts.append('</g>\n</svg>')

svg = "\n".join(svg_parts)
out = "/Users/ruhaanrajadhyaksha/Desktop/sierpinski_k3.svg"
with open(out, "w") as f:
    f.write(svg)
print(f"Written to {out}")
