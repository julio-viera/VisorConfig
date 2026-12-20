# Visor Config

[English](README.md) · [Español](README.es.md) · [Français](README.fr.md) · [Deutsch](README.de.md) · [Italiano](README.it.md)

[Versões e downloads](RELEASES.md)

<img src="docs/images/visor-config.svg" width="300" alt="Visor Config">

O Visor Config é um aplicativo simples e multiplataforma para visualizar, editar, validar e comparar arquivos de configuração em vários formatos. Oferece realce de sintaxe e exportação para vários formatos.

## Arquivos e abas

- **Formatos** — JSON, JSONC, YAML (`.yaml`, `.yml`), TOML, INI (`.ini`, `.cfg`), dotenv (`.env`, `.env.local`) e Java Properties (`.properties`).
- **Abas** — A nova aba exibe um indicador de carregamento enquanto o arquivo abre. Cada aba mantém o formato, o esquema, a posição do cursor, a seleção e a posição de rolagem.
- **Comparação** - Compare duas abas lado a lado, com destaque das diferenças e navegação entre elas.

Ao sair, **Descartar** afeta apenas o documento indicado. **Descartar todas as alterações** fecha o aplicativo sem salvar as alterações pendentes em nenhuma aba.

## Arquivos grandes

Arquivos de até 32 MiB abrem por inteiro. Arquivos maiores abrem em páginas somente para leitura. A numeração das linhas recomeça em cada página e a busca de texto percorre o arquivo inteiro. Para arquivos de até 256 MiB, escolha **Ativar edição e visualizações** para carregar todo o documento.

O editor virtualizado permite editar várias linhas de uma vez. Se alguma linha ultrapassar 65.536 unidades de código UTF-16, use o lápis para editar por trechos.

## Visualizações e edição

| Visualização | Uso |
| --- | --- |
| Texto | Edite com realce de sintaxe e números de linha. Formate ou minifique o documento. |
| Árvore | Expanda seções, edite valores e copie valores ou caminhos. |
| Grafo / Radial | Explore a estrutura do documento. Expanda ramos, desloque a visualização e ajuste o zoom. |
| Tabela | Consulte e edite linhas de uma lista de objetos com os mesmos campos. |

![Árvore com dois perfis de exemplo](docs/images/tree.png)

Pressione **Ctrl+F** (**⌘F** no macOS) para buscar e **Enter** para avançar ao próximo resultado. Após o último, a busca volta ao primeiro. Ative **Mostrar minimapa** nas configurações para navegar com cliques ou arrastando.

Busque no documento ativo por texto ou JSONPath. A barra de status mostra erros de sintaxe. Para JSON, use a opção de esquema para validar o documento com um JSON Schema. Para comparar versões, abra os arquivos em abas separadas e inicie a comparação JSON. As alterações aparecem destacadas lado a lado.

## Exportação

- Converta os dados para JSON, YAML, TOML, INI, dotenv ou Java Properties quando o formato de destino aceitar a estrutura.
- Exporte dados tabulares para CSV. Por exemplo, abra uma lista de perfis com os mesmos campos, mude para **Tabela** e escolha CSV no menu de exportação.
- Exporte o grafo visível para PNG ou SVG. Expanda os ramos que deseja incluir antes de exportar.

![Tabela dos perfis de exemplo](docs/images/table.png)

![Grafo dos perfis de exemplo](docs/images/graph.png)

## Aparência

A aparência segue o tema do sistema e também pode ser definida como clara ou escura. Você pode escolher a paleta de cores, a fonte e seu tamanho.

![Editor JSON no modo escuro com a paleta Ametista](docs/images/editor-json.png)

![Editor YAML no modo claro com a paleta Oceano](docs/images/editor-yaml.png)

![Editor dotenv no modo escuro com a paleta Âmbar](docs/images/editor-env.png)

[Licença GPL 3](LICENSE)
