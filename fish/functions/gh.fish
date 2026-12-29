function gh --description "gh wrapper"
    if [ "$(git rev-parse --is-inside-work-tree 2>/dev/null)" = true ]
        if string match --quiet --regex '(https://|git@)github\.com[:/]Toraja/.*' $(git remote get-url origin)
            __my_gh $argv
            return
        end

        # Use plain text hosts.yml for other repositories
        command gh $argv
        return
    end

    __my_gh $argv
end

function __my_gh --description "gh for my repos"
    set --local pass_name github/cli

    if ! pass show $pass_name >/dev/null
        echo Run "'pass insert $pass_name'" to add GitHub token for GitHub CLI
        return 1
    end

    GH_TOKEN=$(pass show $pass_name | head -n1) command gh $argv
end
