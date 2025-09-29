defmodule RemoteMcpAuthWeb.Router do
  use RemoteMcpAuthWeb, :router

  require Logger

  def log_request(conn, _) do
    IO.puts("\n\n\n")
    IO.inspect("#{conn.method} #{conn.request_path}", label: "path")
    IO.inspect(conn.req_headers, label: "headers")
    IO.inspect(conn.params, label: "params")

    conn
  end

  pipeline :browser do
    plug :accepts, ["html"]
    plug :fetch_session
    plug :fetch_live_flash
    plug :put_root_layout, html: {RemoteMcpAuthWeb.Layouts, :root}
    plug :protect_from_forgery
    plug :put_secure_browser_headers
  end

  pipeline :api do
    plug :log_request
    plug :accepts, ["json", "sse", "html"]
  end

  scope "/", RemoteMcpAuthWeb do
    pipe_through :api

    get "/mcp", McpController, :mcp_get
    post "/mcp", McpController, :mcp_post
    delete "/mcp", McpController, :mcp_delete

    post "/register_oauth_client", McpController, :register_oauth_client
    get "/authorize_oauth_client", McpController, :authorize_oauth_client
    get "/oauth2_userinfo", McpController, :userinfo
    get "/oauth2_revoke", McpController, :revoke
    get "/oauth2_certs", McpController, :certs
    get "/.well-known/oauth-authorization-server", McpController, :well_known_server
    get "/.well-known/oauth-protected-resource", McpController, :well_known_resource
    get "/.well-known/openid-configuration", McpController, :well_known_oidc

    post "/oauth_token", McpController, :oauth_token
  end

  scope "/", RemoteMcpAuthWeb do
    pipe_through :browser
  end

  # Other scopes may use custom stacks.
  # scope "/api", RemoteMcpAuthWeb do
  #   pipe_through :api
  # end

  # Enable LiveDashboard and Swoosh mailbox preview in development
  if Application.compile_env(:remote_mcp_auth, :dev_routes) do
    # If you want to use the LiveDashboard in production, you should put
    # it behind authentication and allow only admins to access it.
    # If your application does not have an admins-only section yet,
    # you can use Plug.BasicAuth to set up some basic authentication
    # as long as you are also using SSL (which you should anyway).
    import Phoenix.LiveDashboard.Router

    scope "/dev" do
      pipe_through :browser

      live_dashboard "/dashboard", metrics: RemoteMcpAuthWeb.Telemetry
      forward "/mailbox", Plug.Swoosh.MailboxPreview
    end
  end
end
