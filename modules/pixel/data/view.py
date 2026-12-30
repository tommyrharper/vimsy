"""Shows a P3 picture in the terminal: python3 view.py picture.ppm"""
import sys

words = open(sys.argv[1]).read().split()
if len(words) < 4 or words[0] != "P3":
    sys.exit("This does not start like a picture: P3, then the size, then 255.")
width, height, top = int(words[1]), int(words[2]), int(words[3])
nums = [int(w) for w in words[4:]]
if len(nums) != width * height * 3:
    sys.exit(f"{width} x {height} dots need {width * height * 3} numbers. Here are {len(nums)}.")
for y in range(height):
    row = ""
    for x in range(width):
        at = (y * width + x) * 3
        r, g, b = [round(n * 5 / top) for n in nums[at:at + 3]]
        row += f"\033[48;5;{16 + 36 * r + 6 * g + b}m  "
    print(row + "\033[0m")
