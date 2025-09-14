defmodule TUICoreTest do
  use ExUnit.Case
  doctest TUICore

  test "greets the world" do
    assert TUICore.hello() == :world
  end
end
