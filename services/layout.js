.pragma library

// Geometry for arranging monitors. Positions are in layout pixels, which means
// after scale and rotation. Nothing here changes its arguments.

function size(o) {
    const turned = o.transform % 2 === 1
    // wlroots divides 32-bit floats and drops the remainder. Do the same, or
    // fractional scales end up one pixel off.
    const scaled = v => Math.trunc(Math.fround(v / Math.fround(o.scale)))
    return {
        w: scaled(turned ? o.height : o.width),
        h: scaled(turned ? o.width : o.height)
    }
}

function rect(o) {
    const s = size(o)
    return { x: o.x, y: o.y, w: s.w, h: s.h }
}

function bounds(outputs) {
    const rects = outputs.map(rect)
    if (rects.length === 0) return { x: 0, y: 0, w: 0, h: 0 }
    const x = Math.min(...rects.map(r => r.x))
    const y = Math.min(...rects.map(r => r.y))
    return {
        x: x,
        y: y,
        w: Math.max(...rects.map(r => r.x + r.w)) - x,
        h: Math.max(...rects.map(r => r.y + r.h)) - y
    }
}

// Length shared by two ranges. Negative when there is a gap between them.
function shared(a, aLength, b, bLength) {
    return Math.min(a + aLength, b + bLength) - Math.max(a, b)
}

function overlaps(a, b) {
    return shared(a.x, a.w, b.x, b.w) > 0 && shared(a.y, a.h, b.y, b.h) > 0
}

function touches(a, b) {
    const h = shared(a.x, a.w, b.x, b.w)
    const v = shared(a.y, a.h, b.y, b.h)
    return (h === 0 && v > 0) || (v === 0 && h > 0)
}

// Slide a range along a neighbour's edge: stay in contact, and line up with its
// start, centre or end when closer than `snap`.
function slide(position, length, start, extent, snap) {
    const contact = Math.min(length, extent) / 4
    const p = Math.max(start - length + contact, Math.min(start + extent - contact, position))
    const guides = [start, start + (extent - length) / 2, start + extent - length]
    const near = guides
        .filter(g => Math.abs(g - p) <= snap)
        .sort((a, b) => Math.abs(a - p) - Math.abs(b - p))
    return Math.round(near.length > 0 ? near[0] : p)
}

// The closest spot to `r` that touches one of `others` and overlaps none.
function attach(r, others, snap) {
    if (others.length === 0) return r
    const spots = []
    for (const o of others) {
        const y = slide(r.y, r.h, o.y, o.h, snap)
        const x = slide(r.x, r.w, o.x, o.w, snap)
        spots.push({ x: o.x - r.w, y: y }, { x: o.x + o.w, y: y },
                   { x: x, y: o.y - r.h }, { x: x, y: o.y + o.h })
    }
    const distance = s => Math.hypot(s.x - r.x, s.y - r.y)
    const free = spots
        .map(s => ({ x: s.x, y: s.y, w: r.w, h: r.h }))
        .filter(s => !others.some(o => overlaps(s, o)))
        .sort((a, b) => distance(a) - distance(b))
    if (free.length > 0) return free[0]

    const last = others.reduce((a, b) => a.x + a.w >= b.x + b.w ? a : b)
    return { x: last.x + last.w, y: last.y, w: r.w, h: r.h }
}

// Keep `fixed` in place, reattach any monitor that is loose or overlapping, then
// shift everything so the top-left corner is 0,0. XWayland mishandles clicks at
// negative positions.
function settle(outputs, fixed) {
    const on = outputs.filter(o => o.enabled)
    if (on.length === 0) return outputs

    const anchor = on.find(o => o.name === fixed) ?? on[0]
    const placed = {}
    placed[anchor.name] = rect(anchor)
    let rest = on.filter(o => o !== anchor)
    while (rest.length > 0) {
        const done = Object.values(placed)
        const next = rest.find(o => {
            const r = rect(o)
            return done.some(p => touches(r, p)) && !done.some(p => overlaps(r, p))
        }) ?? rest[0]
        placed[next.name] = attach(rect(next), done, 0)
        rest = rest.filter(o => o !== next)
    }

    const left = Math.min(...Object.values(placed).map(r => r.x))
    const top = Math.min(...Object.values(placed).map(r => r.y))
    return outputs.map(o => o.enabled
        ? Object.assign({}, o, { x: placed[o.name].x - left, y: placed[o.name].y - top })
        : o)
}

// Where a monitor lands if it is dropped at x,y.
function landing(outputs, name, x, y, snap) {
    const o = outputs.find(o => o.name === name)
    const others = outputs.filter(o => o.enabled && o.name !== name).map(rect)
    const s = size(o)
    return attach({ x: x, y: y, w: s.w, h: s.h }, others, snap)
}

function move(outputs, name, x, y, snap) {
    const spot = landing(outputs, name, x, y, snap)
    return settle(outputs.map(o => o.name === name
        ? Object.assign({}, o, { x: spot.x, y: spot.y }) : o), name)
}

// Change settings of one monitor. When that resizes it, the monitors to its right
// and below move along with its edge.
function change(outputs, name, changes) {
    const before = outputs.find(o => o.name === name)
    const after = Object.assign({}, before, changes)

    if (after.enabled && !before.enabled) {
        const b = bounds(outputs.filter(o => o.enabled))
        after.x = b.x + b.w
        after.y = b.y
    }

    const a = rect(before), z = rect(after)
    const resized = before.enabled && after.enabled
    return settle(outputs.map(o => {
        if (o.name === name) return after
        if (!resized) return o
        return Object.assign({}, o, {
            x: o.x >= a.x + a.w ? o.x + z.w - a.w : o.x,
            y: o.y >= a.y + a.h ? o.y + z.h - a.h : o.y
        })
    }), name)
}
