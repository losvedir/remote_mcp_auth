defmodule RemoteMcpAuthWeb.McpController do
  use RemoteMcpAuthWeb, :controller

  require Logger

  @tunnel "https://grown-trend-seems-privileges.trycloudflare.com"

  plug :check_authorization when action in [:mcp_post, :mcp_get]

  def check_authorization(conn, _) do
    case get_req_header(conn, "authorization") do
      ["Bearer " <> tok] ->
        Logger.info("authorized request")
        assign(conn, :oauth_token, tok)

      _ ->
        Logger.info("unauthorized request")

        conn
        |> put_status(401)
        |> put_resp_header(
          "www-authenticate",
          "Bearer resource_metadata=#{@tunnel}/.well-known/oauth-protected-resource"
        )
        |> json(%{})
        |> halt()
    end
  end

  def mcp_post(conn, %{"method" => "initialize"} = params) do
    conn
    |> put_status(200)
    |> json(%{
      "jsonrpc" => "2.0",
      "id" => params["id"],
      "result" => %{
        "protocolVersion" => "2025-06-18",
        "capabilities" => %{
          "experimental" => %{},
          "prompts" => %{"listChanged" => true},
          "resources" => %{"subscribe" => false, "listChanged" => true},
          "tools" => %{"listChanged" => true}
        },
        "serverInfo" => %{
          "name" => "PagerDuty Incident LookUp",
          "version" => "1.10.1"
        }
      }
    })
  end

  def mcp_post(conn, %{"method" => "notifications/initialized"}) do
    conn
    # MUST BE 202! A 200 here seems to confuse claude.ai
    |> put_status(202)
    |> json(%{})
  end

  def mcp_post(conn, %{"method" => "tools/list"} = params) do
    json(conn, %{
      "jsonrpc" => "2.0",
      "id" => params["id"],
      "result" => %{
        "tools" => [
          %{
            "name" => "pagerduty_user_info",
            "description" => "Returns the PagerDuty user info of the user",
            "inputSchema" => %{"properties" => %{}, "required" => [], "type" => "object"},
            "outputSchema" => %{
              "properties" => %{"result" => %{"title" => "Result", "type" => "text"}},
              "required" => ["result"],
              "type" => "object"
            }
          }
        ]
      }
    })
  end

  def mcp_post(conn, %{"method" => "prompts/list"} = params) do
    conn
    |> json(%{
      "jsonrpc" => "2.0",
      "id" => params["id"],
      "result" => %{
        "prompts" => []
      }
    })
  end

  def mcp_post(conn, %{"method" => "resources/list"} = params) do
    conn
    |> json(%{
      "jsonrpc" => "2.0",
      "id" => params["id"],
      "result" => %{
        "resources" => []
      }
    })
  end

  def mcp_post(
        conn,
        %{"method" => "tools/call", "params" => %{"name" => "pagerduty_user_info"}} = params
      ) do
    user =
      Req.get!("https://api.pagerduty.com/users/me",
        headers: %{authorization: "Bearer #{conn.assigns.oauth_token}"}
      ).body["user"]

    json(conn, %{
      "jsonrpc" => "2.0",
      "id" => params["id"],
      "result" => %{
        "content" => [
          %{
            "type" => "text",
            "text" => "#{user["id"]} - #{user["name"]} - #{user["email"]}"
          }
        ],
        "isError" => false
      }
    })
  end

  def mcp_get(conn, _params) do
    json(conn, %{})
  end

  def mcp_delete(conn, _params) do
    json(conn, %{})
  end

  def well_known_server(conn, _params) do
    json(conn, %{
      authorization_endpoint: "https://identity.pagerduty.com/oauth/authorize",
      token_endpoint: "https://identity.pagerduty.com/oauth/token",
      registration_endpoint: "#{@tunnel}/register_oauth_client",
      scopes_supported: ["openid", "incidents.read", "users.read"]
    })
  end

  def well_known_resource(conn, _params) do
    json(conn, %{
      "resource" => "#{@tunnel}/mcp",
      "authorization_servers" => [@tunnel],
      "scopes_supported" => ["openid", "incidents.read", "users.read"]
    })
  end

  def register_oauth_client(conn, params) do
    IO.inspect(params, label: :register_params)

    conn
    |> put_status(201)
    |> json(%{
      "client_id" => "claude-oauth-client",
      "token_endpoint_auth_method" => "none",
      "scope" => "openid incidents.read users.read"
    })
  end
end
