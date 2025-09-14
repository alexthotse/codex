defmodule QuintessenceElixir.SessionManagerTest do
  use ExUnit.Case, async: false
  alias QuintessenceElixir.SessionManager

  setup do
    # Clean up ETS tables before each test
    :ets.delete_all_objects(:sessions)
    :ok
  end

  describe "create_session/2" do
    test "creates a session with valid parameters" do
      user_id = "test_user"
      config = %{model: "gpt-4", temperature: 0.7}

      {:ok, session} = SessionManager.create_session(user_id, config)

      assert session.id =~ ~r/^session_/
      assert session.user_id == user_id
      assert session.config.model == "gpt-4"
      assert session.config.temperature == 0.7
      assert session.state == :active
      assert session.tasks == []
    end

    test "creates session with default config when none provided" do
      user_id = "test_user"

      {:ok, session} = SessionManager.create_session(user_id)

      assert session.config.model == "gpt-4"
      assert session.config.temperature == 0.7
      assert session.config.max_tokens == 2048
    end
  end

  describe "get_session/1" do
    test "returns session when found" do
      {:ok, session} = SessionManager.create_session("test_user")

      {:ok, retrieved_session} = SessionManager.get_session(session.id)

      assert retrieved_session.id == session.id
      assert retrieved_session.user_id == session.user_id
    end

    test "returns error when session not found" do
      assert {:error, :session_not_found} = SessionManager.get_session("nonexistent")
    end
  end

  describe "update_session_config/2" do
    test "updates session configuration" do
      {:ok, session} = SessionManager.create_session("test_user")
      new_config = %{temperature: 0.9, max_tokens: 1024}

      {:ok, updated_session} = SessionManager.update_session_config(session.id, new_config)

      assert updated_session.config.temperature == 0.9
      assert updated_session.config.max_tokens == 1024
      assert updated_session.config.model == "gpt-4"  # unchanged
    end

    test "returns error for nonexistent session" do
      assert {:error, :session_not_found} = SessionManager.update_session_config("nonexistent", %{})
    end
  end

  describe "end_session/1" do
    test "ends an active session" do
      {:ok, session} = SessionManager.create_session("test_user")

      :ok = SessionManager.end_session(session.id)

      assert {:error, :session_not_found} = SessionManager.get_session(session.id)
    end

    test "returns error for nonexistent session" do
      assert {:error, :session_not_found} = SessionManager.end_session("nonexistent")
    end
  end

  describe "list_sessions/0" do
    test "returns all sessions" do
      {:ok, session1} = SessionManager.create_session("user1")
      {:ok, session2} = SessionManager.create_session("user2")

      sessions = SessionManager.list_sessions()

      assert length(sessions) == 2
      session_ids = Enum.map(sessions, & &1.id)
      assert session1.id in session_ids
      assert session2.id in session_ids
    end

    test "returns empty list when no sessions" do
      assert [] = SessionManager.list_sessions()
    end
  end

  describe "touch_session/1" do
    test "updates session last activity" do
      {:ok, session} = SessionManager.create_session("test_user")
      original_time = session.last_activity

      # Wait a bit to ensure different timestamp
      Process.sleep(10)

      SessionManager.touch_session(session.id)

      {:ok, updated_session} = SessionManager.get_session(session.id)
      assert DateTime.compare(updated_session.last_activity, original_time) == :gt
    end

    test "ignores nonexistent session" do
      # Should not crash
      SessionManager.touch_session("nonexistent")
    end
  end
end
