# Crimson Streets

Protótipo original de um jogo de ação em terceira pessoa, feito em Godot 4 e GDScript. O primeiro marco é uma personagem jogável em um pequeno cenário urbano procedural de Bayview City; todos os elementos visuais atuais são formas 3D geradas pelo próprio projeto, sem assets externos.

## Como executar

1. Instale o Godot 4.
2. Abra `project.godot` no Godot.
3. Execute o projeto com **F6/F5** ou pelo botão **Executar**.

## Controles

| Ação | Controle |
|---|---|
| Mover | `W`, `A`, `S`, `D` ou setas; analógico esquerdo ou direcional |
| Câmera | Mouse ou analógico direito |
| Pular | `Espaço` ou botão A (Xbox) / X (PlayStation) |
| Correr | `Shift`, clique no analógico esquerdo (L3) ou gatilho direito |
| Liberar o cursor | `Esc` |
| Capturar o cursor novamente | Clique do mouse |

O analógico esquerdo controla também a velocidade: inclinar menos faz a personagem andar mais devagar. Os mapeamentos podem ser alterados em `_setup_inputs()` em `scripts/player.gd`.

## Veículos

O mapa inicial inclui um sedan perto do jogador, além de um esportivo e um caminhão mais adiante na rua. Aproxime-se de um veículo e pressione `E` (ou `Y` no controle) para dirigir. Para sair, reduza a velocidade para menos de 8 km/h e pressione `E`/`Y`.

| Ação | Teclado | Controle |
|---|---|---|
| Entrar/sair | `E` | `Y` (Xbox) / Triângulo (PlayStation) |
| Acelerar / frear ou ré | `W` / `S` ou setas | Gatilhos RT / LT |
| Direção | `A` / `D` ou setas | Analógico esquerdo |
| Freio de mão | `Espaço` | `X` (Xbox) / Quadrado (PlayStation) |
| Faróis | `L` | Clique no analógico direito (R3) |
| Desvirar o veículo | `R` | Back/Select |
| Câmera | Mouse | Analógico direito |

O script `scripts/vehicle.gd` monta o chassi, rodas, câmera, faróis e velocímetro. Os limites de velocidade são 150 km/h para o sedan, 230 km/h para o esportivo e 100 km/h para o caminhão.

## Estrutura

```text
assets/       assets originais e licenciados (a adicionar)
scenes/       cenas do jogo
scripts/      lógica em GDScript
docs/         documentação (a adicionar)
tests/        testes (a adicionar)
```

## Próximos marcos

- Mais ruas, interiores e áreas costeiras de Bayview City.
- Pedestres, tráfego e ciclo de dia e noite.
- Missões originais, interface, áudio e otimização.

## Licença

O código é distribuído sob a licença MIT. Consulte `LICENSE`. Adicione apenas assets originais ou com licença compatível e documentada.
