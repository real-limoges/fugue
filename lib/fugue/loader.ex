defmodule Fugue.Loader do
  @moduledoc """
  Supervisor child that computes the shared `:persistent_term` data and steps
  aside. `start_link/1` runs synchronously, so every child started after it
  finds the data in place, and no request ever pays for a put.
  """

  def child_spec(arg) do
    %{id: __MODULE__, start: {__MODULE__, :start_link, [arg]}, restart: :temporary}
  end

  def start_link(_arg) do
    :ok = Fugue.Color.SrgbGamut.load!()
    :ok = FugueWeb.MoodLive.Dataset.load!()
    :ignore
  end
end
