// Which line ends in a PDF text layer are real breaks (title, heading, paragraph end) rather than word wrap?
// The default is "wrap": a wrong break cuts a sentence in half, which is worse than a missed one. So a break needs two
// signs (the next word would have fitted, a wider gap, another type size) or one very wide gap, and nothing against it.
const DANGLING = /(?:^|\s)(?:the|of|and|a|an|to|in|for|with|or|on|by|as|that)$/i;

/** lines: [{text, left, right, top, height}] in reading order. Returns the set of i with a hard break after line i. */
export function hardBreaks(lines) {
  const pitches = [];
  for (let i = 0; i + 1 < lines.length; i++) {
    const d = lines[i + 1].top - lines[i].top;
    if (d > lines[i].height * 0.5 && d < lines[i].height * 4) pitches.push(d);
  }
  const usual = pitches.sort((a, b) => a - b)[pitches.length >> 1];
  const out = new Set();
  for (let i = 0; i + 1 < lines.length; i++) {
    const a = lines[i], b = lines[i + 1], end = a.text.trim(), next = b.text.trim(), d = b.top - a.top;
    if (!end || !next || d <= a.height * 0.5) continue;                    // same row, or on to the next column
    if (/^\p{Ll}/u.test(next) || /[-‐,，;；]$/.test(end) || DANGLING.test(end)) continue;
    let edge = a.right;                                                    // right edge of this column, from the lines around
    for (const c of lines.slice(Math.max(0, i - 6), i + 7)) if (Math.abs(c.left - a.left) < a.height * 3) edge = Math.max(edge, c.right);
    const word = (b.right - b.left) * (next.split(/\s+/)[0].length + 1) / next.length;
    const fits = edge - a.right > word + a.height * 1.5;                   // margin for justified text
    const gap = d > usual * 1.35;
    const size = Math.abs(a.height - b.height) > Math.min(a.height, b.height) * 0.15;
    if (d > usual * 1.9 || fits + gap + size >= 2) out.add(i);
  }
  return out;
}
