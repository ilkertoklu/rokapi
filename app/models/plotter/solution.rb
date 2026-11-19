class Plotter::Solution < RubyLLM::Judge
  model "gpt-6-luna"
  inputs :names

  choice :heart, "From only what is seen and heard here, who is at the heart of it?", -> { names.index_with(nil) }
end
