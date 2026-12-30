-- An island of your own. Every island in Vimsy is a text file like this.
-- Change the words inside the "quotes", but leave the two ids alone.
return {
  id = "myisle",
  name = "My Island",
  about = "This sign is the first thing a visitor reads.",
  intro = "An island made by hand, {{name}}! Small, but all yours.",
  challenges = {
    {
      id = "myisle.first", type = "quiz", name = "My First Question",
      ask = "Which key moves the cursor left?",
      options = { "h", "j", "k", "l" },
      answer = 1,
      why = "h sits furthest left of the four, and left is where it goes.",
    },
  },
}
