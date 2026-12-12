"""How far over the checker's limits a result line is in all (0 = passes, 1 = one whole limit over, 99 = no result)."""
import re
def bad(text):
    if "PASS" in text: return 0.0
    got = re.findall(r"Skinny \w+ ([\d.]+) at t [\d.]+ \(limit ([\d.]+)\)", text)
    return sum(float(v) / float(l) - 1 for v, l in got) if got else 99.0
