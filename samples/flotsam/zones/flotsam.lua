-- Flotsam Reef. Washed in on the tide, and written in a hurry.
return {
  id = "flotsam",
  name = "Flotsam Reef",
  about = "Driftwood, bottles and one left boot."
  challenges = {
    {
      id = "flotsam.boot", type = "quiz", name = "The Left Boot",
      ask = "Which command lists the files in a folder?",
      options = { "ls", "cd", "pwd" },
      answer = 1,
      why = "ls lists. cd moves you about, and pwd says where you are.",
    },
  },
}
