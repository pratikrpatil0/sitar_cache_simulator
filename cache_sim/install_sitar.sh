#!/bin/bash
# =====================================================================
#  install_sitar.sh  --  installs the Sitar framework inside WSL Ubuntu
#  (no sudo needed). Run from Windows with:
#     wsl -e bash ./install_sitar.sh        (run from this folder)
# =====================================================================
set -e

# 1. SCons (Sitar's build tool) -- installed in user space from PyPI
mkdir -p ~/scons_pkg ~/bin
cd ~/scons_pkg
if [ ! -d SCons ]; then
    URL=$(curl -s https://pypi.org/pypi/SCons/json | python3 -c '
import sys, json
d = json.load(sys.stdin)
print([u["url"] for u in d["urls"] if u["filename"].endswith(".whl")][0])')
    curl -sL -o scons.whl "$URL"
    python3 -c 'import zipfile; zipfile.ZipFile("scons.whl").extractall(".")'
fi
cat > ~/bin/scons <<'EOF'
#!/bin/bash
PYTHONPATH=$HOME/scons_pkg exec python3 -c "import SCons.Script; SCons.Script.main()" "$@"
EOF
chmod +x ~/bin/scons
export PATH=$HOME/bin:$PATH
scons --version | head -2

# 2. Sitar itself
cd ~
[ -d sitar ] || git clone https://github.com/sitar-sim/sitar.git
cd ~/sitar
python3 install.py

# 3. Environment variables (added to ~/.bashrc only once)
if ! grep -q "sitar/scripts" ~/.bashrc; then
cat >> ~/.bashrc <<EOF
# ---- Sitar ----
export PATH=\$HOME/bin:\$HOME/sitar/scripts:\$PATH
export LD_LIBRARY_PATH=\$HOME/sitar/translator/antlr3Cruntime/build/lib:\$LD_LIBRARY_PATH
EOF
fi
echo "Sitar installation finished."
