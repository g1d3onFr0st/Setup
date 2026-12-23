
#!/usr/bin/env bash

set -e

KEY="$HOME/.ssh/id_ed25519"
PUB_KEY="$KEY.pub"

echo "================================"
echo "       GitHub SSH Setup"
echo "================================"

# 1. Check SSH key
if [[ -f "$KEY" && -f "$PUB_KEY" ]]; then
    echo "Existing SSH key found!"
else
    echo "No SSH key found."

    read -rp "Would you like to generate one? (y/n): " answer

    if [[ ! "$answer" =~ ^[Yy]$ ]]; then
        echo "Setup cancelled."
        exit 1
    fi

    read -rp "Enter your email: " email

    if [[ -z "$email" ]]; then
        echo "Email cannot be empty."
        exit 1
    fi

    mkdir -p "$HOME/.ssh"
    chmod 700 "$HOME/.ssh"

    ssh-keygen -t ed25519 -C "$email" -f "$KEY"
fi

# 2. Start SSH agent
echo "Starting SSH agent..."
if [[ -z "${SSH_AUTH_SOCK:-}" ]] || ! ssh-add -l >/dev/null 2>&1; then
    eval "$(ssh-agent -s)"
fi

# 3. Add SSH key
echo "Adding SSH key..."
ssh-add "$KEY"

# 4. Check GitHub CLI authentication
echo "Checking GitHub CLI authentication..."

if ! gh auth status -h github.com >/dev/null 2>&1; then
    gh auth login --hostname github.com --git-protocol ssh --web
fi

# 5. Ensure token has SSH key management permission
echo "Checking GitHub token permissions..."

unset GH_TOKEN GITHUB_TOKEN

gh auth refresh -h github.com -s admin:public_key

# 6. Check whether SSH key is registered
echo "Checking GitHub SSH key registration..."

FINGERPRINT=$(ssh-keygen -lf "$PUB_KEY" | awk '{print $2}')

if gh ssh-key list | grep -Fq "$FINGERPRINT"; then
    echo "SSH key already registered with GitHub!"
else
    echo "Registering SSH key with GitHub..."
    gh ssh-key add "$PUB_KEY" --title "$(hostname)"
fi

# 7. Test SSH connection
echo "Testing GitHub SSH connection..."

if ssh -T -o BatchMode=yes -o ConnectTimeout=10 git@github.com 2>&1 | grep -q "successfully authenticated"; then
    echo "SSH authentication successful!"
else
    echo "SSH authentication failed!"
    exit 1
fi

# 8. Final verification
echo "Checking GitHub CLI status..."
gh auth status

echo "================================"
echo "GitHub setup completed!"
echo "================================"
