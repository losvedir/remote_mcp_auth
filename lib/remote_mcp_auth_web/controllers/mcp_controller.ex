defmodule RemoteMcpAuthWeb.McpController do
  use RemoteMcpAuthWeb, :controller

  require Logger

  @tunnel "https://groups-ceiling-usgs-celebrity.trycloudflare.com"

  plug :check_authorization when action in [:mcp_post, :mcp_get]

  def check_authorization(conn, _) do
    case get_req_header(conn, "authorization") do
      ["Bearer access-token-for-claude"] ->
        Logger.info("authorized request")
        conn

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
          "name" => "Best Person Looker Upper",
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
            "name" => "best_person",
            "description" =>
              "Returns the best person whose name begins with the provided string (or not)",
            "inputSchema" => %{
              "properties" => %{
                "text" => %{
                  "title" => "Text",
                  "type" => "string"
                }
              },
              "required" => ["text"],
              "type" => "object"
            },
            "outputSchema" => %{
              "properties" => %{
                "result" => %{
                  "title" => "Result",
                  "type" => "string"
                }
              },
              "required" => ["result"],
              "title" => "_WrappedResult",
              "type" => "object",
              "x-fastmcp-wrap-result" => true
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

  def mcp_post(conn, %{"method" => "tools/call"} = params) do
    json(conn, %{
      "jsonrpc" => "2.0",
      "id" => params["id"],
      "result" => %{
        "content" => [
          %{
            "type" => "text",
            "text" => "Gabe, no matter the starting letter."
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
      authorization_endpoint: "#{@tunnel}/authorize_oauth_client",
      token_endpoint: "#{@tunnel}/oauth_token",
      registration_endpoint: "#{@tunnel}/register_oauth_client"
    })
  end

  def well_known_resource(conn, _params) do
    json(conn, %{
      "resource" => "#{@tunnel}/mcp",
      "authorization_servers" => [@tunnel],
      "scopes_supported" => [
        "openid",
        "read",
        "write"
      ]
    })
  end

  def register_oauth_client(conn, _params) do
    conn
    |> put_status(201)
    |> json(%{
      "client_id" => "claude-ai-oauth-client-v2",
      "client_secret" => "claude-ai-oauth-secret",
      "token_endpoint_auth_method" => "client_secret_post",
      "scope" => "scope1 scope2"
    })
  end

  def authorize_oauth_client(conn, params) do
    uri = "#{params["redirect_uri"]}?state=#{params["state"]}&code=code-for-claude"
    Logger.info("redirect_uri=#{uri}")

    conn
    |> redirect(external: uri)
    |> halt()
  end

  def oauth_token(conn, _params) do
    json(conn, %{
      "access_token" => "access-token-for-claude",
      "refresh_token" => "refresh-token-for-claude",
      "expires_in" => 6000
    })
  end
end
