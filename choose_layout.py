import os
import sys
import termios
import tty

from kittens.tui.handler import result_handler

WIDTH = 15
DIAGRAMS = {
    'stack': [
        '┌───────────┐',
        '│           │',
        '│           │',
        '│           │',
        '│           │',
        '│           │',
        '└───────────┘',
    ],
    'tall': [
        '┌──────┬────┐',
        '│      │    │',
        '│      ├────┤',
        '│      │    │',
        '│      ├────┤',
        '│      │    │',
        '└──────┴────┘',
    ],
    'fat': [
        '┌───────────┐',
        '│           │',
        '│           │',
        '├───┬───┬───┤',
        '│   │   │   │',
        '│   │   │   │',
        '└───┴───┴───┘',
    ],
    'vertical': [
        '┌───────────┐',
        '│           │',
        '├───────────┤',
        '│           │',
        '├───────────┤',
        '│           │',
        '└───────────┘',
    ],
    'horizontal': [
        '┌───┬───┬───┐',
        '│   │   │   │',
        '│   │   │   │',
        '│   │   │   │',
        '│   │   │   │',
        '│   │   │   │',
        '└───┴───┴───┘',
    ],
    'grid': [
        '┌─────┬─────┐',
        '│     │     │',
        '│     │     │',
        '├─────┼─────┤',
        '│     │     │',
        '│     │     │',
        '└─────┴─────┘',
    ],
    'splits': [
        '┌─────┬─────┐',
        '│     │     │',
        '│     ├──┬──┤',
        '│     │  │  │',
        '├─────┤  │  │',
        '│     │  │  │',
        '└─────┴──┴──┘',
    ],
}


def render(names):
    per_row = max(1, (os.get_terminal_size().columns - 2) // (WIDTH + 2))
    lines = ['', '  Choose a layout: press its number, Esc to cancel', '']
    for start in range(0, len(names), per_row):
        cards = []
        for i, name in enumerate(names[start:start + per_row], start + 1):
            cards.append(['\x1b[1m' + f'{i} {name}'.ljust(WIDTH) + '\x1b[m', *(line.ljust(WIDTH) for line in DIAGRAMS[name])])
        lines += ['  ' + '  '.join(parts) for parts in zip(*cards)] + ['']
    return '\r\n'.join(lines)


def main(args):
    names = list(DIAGRAMS)
    sys.stdout.write('\x1b[?25l\x1b[2J\x1b[H' + render(names))
    sys.stdout.flush()
    fd = sys.stdin.fileno()
    old = termios.tcgetattr(fd)
    tty.setraw(fd)
    try:
        while True:
            key = os.read(fd, 32).decode()
            if key in ('\x1b', '\x03', 'q'):
                return None
            if key.isdigit() and 1 <= int(key) <= len(names):
                return names[int(key) - 1]
    finally:
        termios.tcsetattr(fd, termios.TCSANOW, old)


@result_handler()
def handle_result(args, answer, target_window_id, boss):
    if answer:
        boss.active_tab.goto_layout(answer)
