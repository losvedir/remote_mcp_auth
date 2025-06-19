defmodule RemoteMcpAuth.Application do
  # See https://hexdocs.pm/elixir/Application.html
  # for more information on OTP Applications
  @moduledoc false

  use Application

  @impl true
  def start(_type, _args) do
    children = [
      RemoteMcpAuthWeb.Telemetry,
      {DNSCluster, query: Application.get_env(:remote_mcp_auth, :dns_cluster_query) || :ignore},
      {Phoenix.PubSub, name: RemoteMcpAuth.PubSub},
      # Start the Finch HTTP client for sending emails
      {Finch, name: RemoteMcpAuth.Finch},
      # Start a worker by calling: RemoteMcpAuth.Worker.start_link(arg)
      # {RemoteMcpAuth.Worker, arg},
      # Start to serve requests, typically the last entry
      RemoteMcpAuthWeb.Endpoint
    ]

    # See https://hexdocs.pm/elixir/Supervisor.html
    # for other strategies and supported options
    opts = [strategy: :one_for_one, name: RemoteMcpAuth.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # Tell Phoenix to update the endpoint configuration
  # whenever the application is updated.
  @impl true
  def config_change(changed, _new, removed) do
    RemoteMcpAuthWeb.Endpoint.config_change(changed, removed)
    :ok
  end
end
