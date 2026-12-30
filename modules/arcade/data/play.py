# The cabinet: it draws and keeps the rules. The thinking is in brain.py.
#   python3 play.py       the machine (X) against the champion of the pier (O)
#   python3 play.py all   against everything anybody could ever do
#   python3 play.py me    against you
import sys
from functools import lru_cache

sys.dont_write_bytecode = True
import brain  # noqa: E402
from board import winner, free, put  # noqa: E402

# Remember every answer, so no board is worked out twice.
brain.score = lru_cache(maxsize=None)(brain.score)


def machine(board):
    return max(free(board), key=lambda i: brain.score(put(board, i, "X"), "O"))


def champion(board):
    for who in "OX":
        for i in free(board):
            if winner(put(board, i, who)):
                return i
    return 4 if board[4] == "." else free(board)[0]


def draw(boards, numbers=False):
    for r in range(3):
        rows = []
        for b in boards:
            cells = [b[i] if b[i] != "." else (str(i + 1) if numbers else " ") for i in range(r * 3, r * 3 + 3)]
            rows.append("|".join(cells))
        print("  " + "   ".join(rows))
        if r < 2:
            print("  " + "   ".join(["-+-+-"] * len(boards)))
    print()


def show():
    board, turn, seen = "." * 9, "X", []
    while free(board) and not winner(board):
        board = put(board, machine(board) if turn == "X" else champion(board), turn)
        turn = "O" if turn == "X" else "X"
        seen.append(board)
    print("  X is the machine, O is the champion of the pier.\n")
    draw(seen)
    print({"X": "  THE MACHINE WINS!", "O": "  THE MACHINE LOSES. Again.",
           "": "  A DRAW. The champion found no way through."}[winner(board)])


def every(board, turn, count):
    if winner(board) or not free(board):
        count[winner(board)] += 1
    elif turn == "X":
        every(put(board, machine(board), "X"), "O", count)
    else:
        for i in free(board):
            every(put(board, i, "O"), "X", count)


def play_all():
    count = {"X": 0, "O": 0, "": 0}
    every("." * 9, "X", count)
    every("." * 9, "O", count)
    print("\n  Every game that can be played against this machine:\n")
    print("  won   %4d\n  drawn %4d\n  lost  %4d\n" % (count["X"], count[""], count["O"]))
    print("  IT CANNOT BE BEATEN." if count["O"] == 0 else "  It can be beaten.")
    return count["O"]


def play_me():
    board, turn = "." * 9, "O"
    print("\n  You are O, and you begin. Type the number of a square.\n")
    while free(board) and not winner(board):
        if turn == "O":
            draw([board], True)
            pick = input("  your square: ").strip()
            if pick not in [str(i + 1) for i in free(board)]:
                print("  That square is not free.\n")
                continue
            board, turn = put(board, int(pick) - 1, "O"), "X"
        else:
            board, turn = put(board, machine(board), "X"), "O"
    draw([board])
    print({"X": "  THE MACHINE WINS!", "O": "  YOU WIN! That should not be possible.", "": "  A draw. Nobody does better."}[winner(board)])


mode = sys.argv[1] if len(sys.argv) > 1 else ""
if mode == "all":
    sys.exit(1 if play_all() else 0)
elif mode == "me":
    try:
        play_me()
    except (EOFError, KeyboardInterrupt):
        print("\n  Off you go, then.")
else:
    show()
