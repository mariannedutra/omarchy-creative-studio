# Omarchy Creative Studio

![Omarchy Creative Studio](docs/images/banner.png)

Transforma uma máquina com [Omarchy](https://omarchy.org) numa estação de vídeo: editores, motion graphics,
animação, templates de código para vídeo, imagens por IA local e scripts de automação, tudo num menu de teclado.
Foi montado para você e um agente de IA fazerem vídeos juntos, e contorna as limitações do DaVinci Resolve no Linux.

🇺🇸 [Read in English](README.md)

<p align="center"><img src="docs/images/menu.png" alt="O menu creative-studio (Super+Ctrl+G)" width="560"></p>

## Por que este projeto existe

Eu faço vídeos sobre tecnologia e quis ver até onde as ferramentas livres e gratuitas vão no Linux antes de pagar
por qualquer coisa. A resposta: muito longe. DaVinci Resolve, Blender, Krita, um editor novo que agentes de IA
conseguem operar, frameworks que transformam HTML ou Python em vídeo, modelos de imagem que rodam numa placa de
vídeo de jogos. Só que cada peça tinha seu porém: o Resolve no Linux importa vídeo de celular sem som, ferramentas
Python brigam por versões, licenças de modelos escondem cláusulas não comerciais. Este repositório é o resultado
depois de resolver tudo isso, numa instalação só.

Ele serve para dois tipos de pessoa:

- **Se você quer experimentar:** abra o menu, renderize um template, gere uma imagem e siga o
  [tutorial do primeiro vídeo](docs/FIRST-VIDEO.md) (em inglês). Não há nada para comprar nem conta para criar.
- **Se você quer produzir:** um fluxo no Resolve que resolve o áudio e a entrega, um kit de marca (abertura, lower
  third, encerramento) em 16:9 e 9:16, legendas geradas na GPU, e só assets e modelos que você pode usar em vídeos
  monetizados.

**Feito para trabalhar com agentes de IA.** Tudo aqui é texto puro e roda pela linha de comando. Todo script tem
`--help`, `--dry-run` quando faz sentido e saída que uma máquina lê (o `prepare-video` grava `report.md` e
`outputs.json`). Os templates são HTML, React e Python que um agente consegue editar, e o editor
[Drift](docs/DRIFT.md) tem um servidor MCP: um agente como o Claude Code importa o material, corta, põe legendas e
exporta. Este studio foi construído assim.

## O que vem junto

| | |
|---|---|
| **Edição** | DaVinci Resolve (pelo Omarchy), Drift, Kdenlive, LosslessCut, HandBrake, OBS |
| **Motion e animação** | Blender, Friction, Glaxnimate, Inkscape, Krita, OpenToonz, Synfig |
| **Código para vídeo** | HyperFrames, Remotion, Manim, Motion Canvas, com 15 templates iniciais em 16:9, 9:16 e 1:1 |
| **Automação** | `prepare-video` (análise, legendas, sugestões de corte, proxies), `resolve-prep`, `export-aac`, Faster Whisper na GPU |
| **IA local** | ComfyUI em 127.0.0.1 com texto → imagem, edição com referências e remoção de fundo; todos os modelos permitem uso comercial. [Modelos](docs/AI-MODELS.md) |
| **Assets** | Bebas Neue, Caveat, Inter, Montserrat, ~16.000 ícones SVG (Lucide, Tabler, Phosphor), overlays de filme gerados na máquina. [Licenças](docs/ASSET-LICENSES.md) |
| **Integração com o Omarchy** | menu `creative-studio`, `Super+Ctrl+G`, atalho no lançador, scripts no menu do Resolve, `creative-studio diag` |

![Quadros renderizados pelos templates iniciais](docs/images/templates.png)
<sub>Quadros dos templates iniciais, renderizados numa instalação nova: abertura e tabela comparativa em
HyperFrames, gráfico em Remotion, aula de SQL em Manim, card de produto em HyperFrames e código em Motion Canvas.</sub>

## Como as peças se encaixam

![Entradas → comandos do studio → Resolve ou Drift → MP4](docs/images/workflow.png)

Suas gravações, seu código e seus prompts passam pelos comandos do studio, e o resultado vai para o Resolve ou
para o Drift. No fim, o `export-aac` gera o arquivo que você sobe. Os originais são só lidos, nunca alterados.

## Instalação

```bash
git clone https://github.com/mariannedutra/omarchy-creative-studio.git ~/Projects/omarchy-creative-studio
cd ~/Projects/omarchy-creative-studio
./install.sh
```

Instale o DaVinci Resolve pelo menu do Omarchy (**Install > Editing**), abra uma vez e rode `./install.sh integrate`
de novo para os scripts entrarem no menu dele. Rode `creative-studio diag`: todas as linhas devem mostrar ✔.

<details><summary>Como fica o <code>creative-studio diag</code></summary>

![Saída do creative-studio diag](docs/images/diag.png)

</details>

O `install.sh` roda estas etapas em ordem, e você pode rodar qualquer uma sozinha:

| Etapa | O que faz | sudo |
|---|---|---|
| `update` | `omarchy-update` completo antes, porque instalar com a base de pacotes desatualizada é atualização parcial | sim |
| `packages` | Pacotes do repositório oficial ([por que cada um](docs/PACKAGES.md)) | sim |
| `aur` | `losslesscut-bin`, `friction` (revise os PKGBUILDs que o yay mostra) | sim |
| `drift` | Última versão do Drift (AppImage) em `~/Applications`, conferida com o SHA256SUMS | não |
| `integrate` | Pastas em `~/CreativeStudio`, links para este repositório, comandos, lançador, atalho, scripts do Resolve | não |
| `envs` | Ambientes Python (uv) e Node (npm) a partir dos lockfiles | não |
| `comfyui` | ComfyUI numa tag fixa, lendo os modelos de `~/CreativeStudio/AI/Models` | não |
| `models` | Os três modelos essenciais, 17 GB (pergunta antes) | não |
| `assets` | Fontes, ícones e overlays, cada um com sua licença | não |
| `verify` | Confere tudo | não |

```bash
./install.sh integrate envs   # só pastas, comandos e ambientes, sem pacotes
```

Seus arquivos ficam em `~/CreativeStudio`. Use `CREATIVE_STUDIO_DIR` para outra pasta. As pastas de código lá são
links para este repositório, então `git pull` atualiza; os projetos e templates iniciais são copiados uma vez e
ficam seus para mudar. Nada é sobrescrito.

## Uso diário

| Teclas | Comando | |
|---|---|---|
| `Super+Ctrl+G` | `creative-studio` | Menu com tudo |
| | `creative-studio diag` / `gpu` | Confere a instalação e a GPU |
| | `resolve-prep` / `resolve-status` | Prepara o material para o Resolve |
| | `creative-studio render-brand <marca>` | Sua abertura, lower third e encerramento |
| | `creative-studio <script> --help` | Qualquer um dos 20 scripts em `Scripts/` |

Se o `Super+Ctrl+G` já estiver ocupado na sua máquina, o instalador pula e avisa.

**Hardware.** Testado numa NVIDIA RTX 5070 (12 GB). Encode por NVENC, Faster Whisper e ComfyUI precisam de GPU
NVIDIA; os editores e os templates rodam onde o Omarchy roda. Uma coisa pesada por vez: `creative-studio comfyui
stop` antes de uma sessão grande no Resolve ou no Blender.

## Documentação (em inglês)

- [Guia](docs/GUIDE.md): a pasta do studio, fluxos (Resolve no Linux, gravações, legendas, código para vídeo, kit
  de marca, IA local, Drift, música), GPU e VRAM, solução de problemas
- [Seu primeiro vídeo](docs/FIRST-VIDEO.md): do vídeo do celular ao upload, passo a passo
- [Drift e agentes de IA](docs/DRIFT.md): conectar um agente por MCP, templates, Drift ou Resolve
- [Pacotes e decisões](docs/PACKAGES.md): o que é instalado, de onde, e o que ficou de fora de propósito
- [Modelos de IA](docs/AI-MODELS.md) e [licenças dos assets](docs/ASSET-LICENSES.md)

Combina com o [Omarchy Music Studio](https://github.com/mariannedutra/omarchy-music-studio): com os dois instalados,
as exportações dele aparecem em `Assets/Music` e o menu abre ele.

## Desinstalar

```bash
./uninstall.sh
```

Remove os comandos, o lançador, o atalho, os scripts do Resolve e os links de `~/CreativeStudio` para este
repositório, e mostra o comando para remover os pacotes. Seus projetos, assets, modelos e renders nunca são tocados.

## Licença

O código, a documentação e os templates são [MIT](LICENSE). A cópia do GSAP dentro de cada template HyperFrames mantém a própria licença gratuita (uso comercial permitido).
Fontes, ícones e modelos baixados mantêm suas próprias licenças; veja [ASSET-LICENSES.md](docs/ASSET-LICENSES.md) e [AI-MODELS.md](docs/AI-MODELS.md).
