// An e-mail address whose domain is a near miss of a common one
// (ola@gmial.com, kari@hotmail.con), and the address it most likely is.
// A DNS check cannot catch these: gmai.com takes mail, a stranger's. So it
// is only ever a suggestion.
//
// Same approach as NSF's interessemelding form and Vi's sign-up forms.
const DOMAINS = [
  "gmail.com", "hotmail.com", "hotmail.no", "outlook.com", "outlook.no", "live.no", "live.com",
  "icloud.com", "me.com", "yahoo.com", "yahoo.no", "online.no", "msn.com",
  "gmx.com", "protonmail.com", "proton.me", "googlemail.com"
]

// Endings that are nobody's, only a slip of the finger.
const ENDING_SLIPS = { con: "com", cmo: "com", ocm: "com", comm: "com", cpm: "com", xom: "com", vom: "com", nno: "no", noo: "no", nop: "no" }

// The address it most likely is, or null when there is nothing to suggest.
export function suggestEmail(value) {
  const written = (value || "").trim()
  const at = written.lastIndexOf("@")
  if (at < 1) return null

  const local = written.slice(0, at)
  const domain = written.slice(at + 1).toLowerCase()
  if (domain === "" || DOMAINS.includes(domain)) return null

  const likely = nearestDomain(domain) || endingFixed(domain)
  return likely ? `${local}@${likely}` : null
}

// A short name (me, msn, gmx, live) is allowed one slip, a longer one two.
// Otherwise me.com would claim every short domain in the country.
function nearestDomain(domain) {
  let nearest = null
  let fewest = Infinity
  for (const candidate of DOMAINS) {
    const allowed = candidate.split(".")[0].length >= 5 ? 2 : 1
    const slips = distance(domain, candidate)
    if (slips <= allowed && slips < fewest) [nearest, fewest] = [candidate, slips]
  }
  return nearest
}

function endingFixed(domain) {
  const dot = domain.lastIndexOf(".")
  const ending = ENDING_SLIPS[domain.slice(dot + 1)]
  return dot > 0 && ending ? `${domain.slice(0, dot)}.${ending}` : null
}

// How many letters are wrong, missing, extra or swapped with the next one
// (gmial): optimal string alignment distance.
function distance(a, b) {
  const d = Array.from({ length: a.length + 1 }, (_, i) => [i, ...Array(b.length).fill(0)])
  for (let j = 1; j <= b.length; j++) d[0][j] = j
  for (let i = 1; i <= a.length; i++) {
    for (let j = 1; j <= b.length; j++) {
      const cost = a[i - 1] === b[j - 1] ? 0 : 1
      d[i][j] = Math.min(d[i - 1][j] + 1, d[i][j - 1] + 1, d[i - 1][j - 1] + cost)
      if (i > 1 && j > 1 && a[i - 1] === b[j - 2] && a[i - 2] === b[j - 1]) d[i][j] = Math.min(d[i][j], d[i - 2][j - 2] + 1)
    }
  }
  return d[a.length][b.length]
}
