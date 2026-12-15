function vtx --description "switch VAULT_ADDR between logged-in Vault servers; -a adds one"
    # Servers are the ones ~/.bin/vault-token-helper has stored tokens for.
    # usage: vtx [query]
    #        vtx -a address [-r role] [-- vault login args...]   (login args default to -method=oidc)
    # With no servers yet and no -a, it prompts for the address.
    argparse --stop-nonopt a/add= r/role= -- $argv
    or return

    set -l servers
    for f in ~/.vault-tokens/*/addr
        test -f $f; and set -a servers (cat $f)
    end

    if set -q _flag_add; or test (count $servers) -eq 0
        set -l addr $_flag_add
        if test -z "$addr"
            read -P "Vault address: " addr
            or return
        end
        test -n "$addr"; or return 1
        string match -qr '^https?://' -- $addr; or set addr https://$addr
        set addr (string trim -r -c / -- $addr)

        set -l login_args $argv
        test (count $login_args) -gt 0; or set login_args -method=oidc
        set -q _flag_role; and set -a login_args role=$_flag_role

        set -l prev $VAULT_ADDR
        set -gx VAULT_ADDR $addr
        if not vault login $login_args
            if test -n "$prev"
                set -gx VAULT_ADDR $prev
            else
                set -e VAULT_ADDR
            end
            return 1
        end
        echo "VAULT_ADDR=$VAULT_ADDR"
        return
    end

    set -l addr (printf '%s\n' $servers | sort | fzf --query "$argv" --select-1 --header "VAULT_ADDR=$VAULT_ADDR")
    or return
    set -gx VAULT_ADDR $addr
    echo "VAULT_ADDR=$VAULT_ADDR"
end
