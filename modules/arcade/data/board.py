# The board is a text of nine letters: "X", "O", or "." for a free square.
LINES = ["012", "345", "678", "036", "147", "258", "048", "246"]


def winner(board):
    """Who has three in a row? "X", "O", or "" for nobody."""
    for line in LINES:
        three = board[int(line[0])] + board[int(line[1])] + board[int(line[2])]
        if three in ["XXX", "OOO"]:
            return three[0]
    return ""


def free(board):
    """The numbers of the free squares."""
    return [i for i in range(9) if board[i] == "."]


def put(board, square, who):
    """A new board, with one more mark on it."""
    return board[:square] + who + board[square + 1:]
