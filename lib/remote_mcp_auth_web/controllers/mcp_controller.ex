defmodule RemoteMcpAuthWeb.McpController do
  use RemoteMcpAuthWeb, :controller

  require Logger

  @tunnel "https://chair-election-cohen-delhi.trycloudflare.com"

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
            "name" => "pagerduty_user_info",
            "description" => "Returns the PagerDuty user info of the user",
            "inputSchema" => %{
              "properties" =>
                %{
                  # "text" => %{
                  #   "title" => "Incident ID",
                  #   "type" => "string"
                  # }
                },
              "required" => [],
              # "required" => ["text"],
              "type" => "object"
            },
            "outputSchema" => %{
              "properties" => %{
                "result" => %{
                  "title" => "Result",
                  "type" => "text"
                }
              },
              "required" => ["result"],
              # "title" => "_WrappedResult",
              "type" => "object"
              # "x-fastmcp-wrap-result" => true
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
    resp =
      Req.get!("https://api.pd-staging.com/users/me",
        headers: %{authorization: "Bearer #{conn.assigns.oauth_token}"}
      ).body

    IO.inspect(conn.assigns.oauth_token, label: "token")
    IO.inspect(resp, label: "response_body")

    json(conn, %{
      "jsonrpc" => "2.0",
      "id" => params["id"],
      "result" => %{
        "content" => [
          %{
            "type" => "text",
            "text" => "#{resp["user"]["id"]} - #{resp["user"]["name"]} - #{resp["user"]["email"]}"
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
      # authorization_endpoint: "#{@tunnel}/authorize_oauth_client",
      # token_endpoint: "#{@tunnel}/oauth_token",
      authorization_endpoint: "https://identity.pd-staging.com/oauth/authorize",
      token_endpoint: "https://identity.pd-staging.com/oauth/token",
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

  def well_known_oidc(conn, _params) do
    json(conn, %{
      issuer: "#{@tunnel}",
      # authorization_endpoint: "https://example.com/oauth2/authorize",
      # token_endpoint: "https://example.com/oauth2/token",
      authorization_endpoint: "#{@tunnel}/authorize_oauth_client",
      token_endpoint: "#{@tunnel}/oauth_token",
      userinfo_endpoint: "#{@tunnel}/oauth2_userinfo",
      revocation_endpoint: "#{@tunnel}/oauth2_revoke",
      jwks_uri: "#{@tunnel}/oauth2_certs",
      response_types_supported: ["code"],
      subject_types_supported: [
        "public",
        "pairwise"
      ],
      id_token_signing_alg_values_supported: [
        "RS256"
      ],
      scopes_supported: [
        "openid",
        "read",
        "write"
      ],
      token_endpoint_auth_methods_supported: [
        "client_secret_basic"
        # "client_secret_post"
        # "none"
      ],
      claims_supported: [
        "sub",
        "iss",
        "aud",
        "exp",
        "iat",
        "name",
        "email"
      ],
      code_challenge_methods_supported: [
        # "plain",
        "S256"
      ]
    })
  end

  def register_oauth_client(conn, _params) do
    conn
    |> put_status(201)
    |> json(%{
      "client_id" => "claude-oauth-client",
      "token_endpoint_auth_method" => "none",
      "scope" => "openid read write"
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

  def userinfo(conn, _params), do: json(conn, %{})
  def revoke(conn, _params), do: json(conn, %{})
  def certs(conn, _params), do: json(conn, %{})
end
