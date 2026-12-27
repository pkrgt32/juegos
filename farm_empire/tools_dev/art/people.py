"""Personajes 24x34: 5 direcciones dibujadas (S, SE, E, NE, N); las otras 3 se reflejan en el motor."""
from pixel import *
DIRS = ['s', 'se', 'e', 'ne', 'n']
LOOKS = {
    'player': dict(skin='skin', hair='hair', shirt='red', pants='blue', hat='straw', hatk='wide'),
    'player_f': dict(skin='skin', hair='orange', shirt='leaf', pants='blue', hat='straw', hatk='wide', long=True),
    'rosa': dict(skin='skin', hair='white', shirt='pink', pants='purple', hatk='bun', skirt=True, long=True),
    'tomas': dict(skin='skin', hair='hair', shirt='white', pants='bark', hat='red', hatk='cap', apron='cream'),
    'elena': dict(skin='skin2', hair='hair', shirt='blue', pants='stone', hatk=None, long=True),
    'bruno': dict(skin='skin', hair='white', shirt='cream', pants='stone', hat='cream', hatk='cap', apron='white'),
    'lia': dict(skin='skin2', hair='red', shirt='forest', pants='bark', hat='leaf', hatk='hood', long=True, skirt=True),
    'fermin': dict(skin='skin', hair='hair', shirt='orange', pants='blue', hat='bark', hatk='wide'),
    'nadia': dict(skin='skin2', hair='hair', shirt='water', pants='cream', hatk='bun', long=True),
    'ulises': dict(skin='skin', hair='hair', shirt='stone', pants='bark', hatk=None, apron='bark', beard=True),
    'gaspar': dict(skin='skin', hair='white', shirt='purple', pants='stone', hat='red', hatk='cap', beard=True),
    'jacinto': dict(skin='skin2', hair='hair', shirt='white', pants='blue', hat='straw', hatk='wide', beard=True),
    'olga': dict(skin='skin', hair='orange', shirt='water', pants='pink', hatk='bun', skirt=True, long=True, apron='white'),
    'francisco': dict(skin='skin2', hair='white', shirt='cream', pants='bark', hat='straw', hatk='wide', beard=True),
    'godin': dict(skin='skin', hair='hair', shirt='white', pants='stone', hatk=None),
    'vecino1': dict(skin='skin', hair='yellow', shirt='purple', pants='blue', hatk=None),
    'vecino2': dict(skin='skin2', hair='hair', shirt='yellow', pants='red', hatk=None, long=True, skirt=True),
}

def person(look, d, fr):
    """fr: 0 quieto, 1..4 caminar, 5 alza la herramienta, 6 golpea"""
    k = LOOKS[look]; c = C(26, 36, 13, 32); S = R[k['skin']]; H = R[k['hair']]; T = R[k['shirt']]; P = R[k['pants']]
    X = 13; di = DIRS.index(d); side = [0, .5, 1, .6, 0][di]; back = di >= 3
    bob = 1 if fr in (2, 4) else 0
    if fr == 6: bob = -1
    y0 = 32
    # piernas
    sw = {0: 0, 1: 2, 2: 0, 3: -2, 4: 0, 5: 0, 6: 0}[fr]
    lean = 1 if fr == 6 and side else 0
    for i, s in ((-1, 1), (1, -1)):
        lift = 1 if (fr == 2 and i > 0) or (fr == 4 and i < 0) else 0
        if side == 1: lx = X - 2 + s * sw + (i > 0)
        else: lx = X + (-4 if i < 0 else 1) + int(round(s * sw * side)); lift = max(lift, 1 if s * sw > 0 and side < 1 else 0)
        t = 2 if i < 0 else 1
        if not k.get('skirt'): c.rect(lx, y0 - 8 + 0, 3, 6 - lift, P[t + 1]); c.rect(lx + 2, y0 - 8, 1, 6 - lift, P[t])
        else: c.rect(lx, y0 - 5, 3, 3 - lift, S[2])
        c.rect(lx, y0 - 2 - lift, 3 + (1 if side == 1 else 0), 2, R['bark'][1])
    by = y0 - 17 - bob
    w = 8 if side < 1 else 6; x0 = X - w // 2 + lean
    def arm(x, front):
        s = {1: 1, 3: -1}.get(fr, 0) * (1 if front else -1)
        if fr == 5 and front: c.rect(x, by - 4, 2, 6, T[3]); c.rect(x, by - 6, 2, 2, S[3]); return
        if fr == 6 and front: c.rect(x + (1 if side else 0), by + 4, 3, 3, T[2]); c.rect(x + (2 if side else 0), by + 7, 2, 2, S[3]); return
        ox = int(round(s * side * 2)); oy = -abs(s) if side < 1 else 0
        c.rect(x + ox // 2, by + 1, 2, 4, T[3 if front else 1]); c.rect(x + ox, by + 5 + oy, 2, 3, S[3 if front else 2])
    if side == 1: arm(x0 + 3, False)
    elif back: arm(x0 + w, False)
    # torso
    c.rect(x0, by, w, 9, T[2]); c.rect(x0, by, 2, 9, T[3]); c.rect(x0 + w - 1, by, 1, 9, T[1]); c.rect(x0 + 1, by, w - 2, 1, T[3])
    if k.get('skirt'):
        for i in range(5): c.rect(x0 - i // 2, by + 8 + i, w + 2 * (i // 2), 1, P[3 if i < 2 else 2]); c.p(x0 + w - 1 + i // 2, by + 8 + i, P[1])
    else: c.rect(x0, by + 8, w, 2, P[2]); c.rect(x0, by + 8, w, 1, R['bark'][1])
    if k.get('apron') and not back:
        A = R[k['apron']]; c.rect(x0 + 1 + int(side), by + 3, w - 2, 9, A[3]); c.rect(x0 + w - 2 + int(side), by + 3, 1, 9, A[2])
    elif look.startswith('player') :
        c.rect(x0 + 1, by, 1, 8, P[3]); c.rect(x0 + w - 2, by, 1, 8, P[2])
        if not back: c.rect(x0 + 1, by + 5, w - 2, 4, P[2]); c.rect(x0 + 1, by + 5, 2, 4, P[3])
    if side == 1: arm(X - 1 + lean, True)
    else:
        arm(x0 + w if not back else x0 - 2, True); 
        if not back: arm(x0 - 2, False if fr in (5, 6) else True)
    # cabeza
    hx, hy = X - 5 + lean, by - 10; look_x = int(round(side * 2)) 
    c.rect(hx + 1, hy, 8, 10, S[3]); c.rect(hx, hy + 1, 10, 8, S[3]); c.rect(hx + 8, hy + 2, 2, 7, S[2]); c.rect(hx + 1, hy + 9, 8, 1, S[2])
    if not back:
        ex = hx + 2 + look_x
        if side < 1: 
            for e in (ex, ex + 4): c.rect(e, hy + 5, 1 if side else 2, 2, INK); 
            if side == 0: c.p(ex + 1, hy + 5, R['white'][4]); c.p(ex + 5, hy + 5, R['white'][4])
            c.p(ex, hy + 7, R['pink'][3]); c.p(ex + 5 - look_x, hy + 7, R['pink'][3]); c.rect(ex + 2, hy + 8, 2, 1, S[1])
        else: c.rect(hx + 7, hy + 5, 1, 2, INK); c.p(hx + 10, hy + 6, S[3]); c.p(hx + 7, hy + 8, S[1]); c.p(hx + 6, hy + 7, R['pink'][3])
        if k.get('beard'): c.rect(hx + 1 + look_x, hy + 7, 8 - look_x + (1 if side == 1 else 0), 4, H[2]); c.rect(ex + 2, hy + 8, 2, 1, S[1])
        # pelo
        c.rect(hx + 1, hy - 1, 8, 3, H[2]); c.rect(hx, hy, 10, 2, H[2]); c.rect(hx + 1, hy - 1, 4, 1, H[3])
        c.rect(hx, hy + 1, 1 + look_x + (side == 1) * 2, 6, H[2])
        if side < 1: c.rect(hx + 9, hy + 1, 1, 4 + (3 if k.get('long') else 0), H[1])
        if k.get('long'): c.rect(hx - (side < 1), hy + 3, 1 + look_x, 9, H[2])
    else:
        c.rect(hx, hy, 10, 9, H[2]); c.rect(hx + 1, hy - 1, 8, 11, H[2]); c.rect(hx + 1, hy, 3, 6, H[3]); c.rect(hx + 8, hy + 2, 2, 7, H[1])
        if side: c.rect(hx + 9, hy + 5, 1, 3, S[3])
        if k.get('long'): c.rect(hx + 1, hy + 8, 8, 6, H[2]); c.rect(hx + 7, hy + 8, 2, 6, H[1])
    hk = k.get('hatk')
    if hk == 'bun': c.ball(X - side * 3, hy - 2, 3, 3, H, .1)
    elif hk:
        Q = R[k['hat']]
        if hk == 'wide':
            c.ball(X, hy + 1.5, 8.5, 3, Q, .12); c.rect(X - 4, hy - 4, 8, 5, Q[3]); c.rect(X - 3, hy - 5, 6, 1, Q[4]); c.rect(X - 4, hy - 4, 2, 4, Q[4]); c.rect(X + 2, hy - 4, 2, 5, Q[2]); c.rect(X - 4, hy, 8, 1, R['red'][2])
        elif hk == 'cap':
            c.rect(X - 5, hy - 2, 10, 4, Q[3]); c.rect(X - 4, hy - 3, 8, 1, Q[4]); c.rect(X + 3, hy - 2, 2, 4, Q[2])
            if not back: c.rect(X - 4 + look_x * 2, hy + 2, 8, 1, Q[1])
        elif hk == 'hood':
            c.rect(hx - 1, hy - 1, 12 if back else 3, 9, Q[2]); c.rect(hx, hy - 3, 10, 4, Q[3]); c.rect(hx + 9, hy - 1, 2, 9, Q[1])
    return c.outline()

def bird(f):
    c = C(12, 12, 6, 10); c.ball(6, 7, 3.2, 2.6, R['blue'], .1); c.ball(8, 5, 2, 2, R['blue'], .15); c.p(9, 4, INK); c.p(10, 5, R['yellow'][2]); c.p(2, 6, R['blue'][1]); c.p(6, 8, R['cream'][4])
    if f: c.rect(3, 2, 3, 4, R['blue'][3])
    else: c.rect(4, 6, 3, 2, R['blue'][1]); c.p(6, 10, R['orange'][2])
    return c.outline()
def crow(f):
    """Pájaro comilón: 0 parado, 1 alas arriba, 2 picando el suelo."""
    c = C(18, 16, 8, 14); K = [rgb('15131f'), rgb('262338'), rgb('3a3654'), rgb('57527a'), rgb('7d78a3')]; hy = 11 if f == 2 else 5; hx = 13
    c.ball(8, 9, 4.6, 3.2, K, .1); c.ball(hx, hy, 2.6, 2.5, K, .12); c.rect(1, 8 if f == 2 else 9, 4, 2, K[1]); c.rect(hx + 2, hy + (1 if f == 2 else 0), 2, 1, R['yellow'][2]); c.p(hx + 1, hy - 1, R['white'][4])
    if f == 1: c.rect(4, 1, 5, 6, K[3]); c.rect(4, 1, 2, 4, K[2])
    else: c.rect(5, 7, 5, 3, K[1]); c.p(7, 13, R['orange'][2]); c.p(9, 13, R['orange'][2])
    return c.outline()
def butterfly(f):
    c = C(10, 9, 5, 8); w = 3 if f == 0 else 1
    c.rect(5 - w, 2, w, 3, R['orange'][3]); c.rect(6, 2, w, 3, R['orange'][3]); c.rect(5 - w, 5, max(1, w - 1), 2, R['yellow'][3]); c.rect(6, 5, max(1, w - 1), 2, R['yellow'][3]); c.rect(5, 2, 1, 5, INK); return c
