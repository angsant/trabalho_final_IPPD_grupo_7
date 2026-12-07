# Problema D: Bucketsort paralelizado com OpenMP

---

## 1. Descrição do problema

O programa recebe um arquivo de entrada com uma quantidade de 1 milhão de strings em ordem decrescente. A finalidade do programa é receber estas entradas e ordená-las em ordem crescente usando o método de ordenação Bucketsort.

No arquivo e entrada, temos os números iniciais que são tamanho de cada string, contando o fim da string, a quantidade n de strings, o offset, que é o código ASCII do menor caractere, o maior índice de balde, que no caso é 9, sendo 10 baldes de 0 a 9 e as strings para serem ordenadas.

A saída do programa será o conjunto das mesmas strings, mas em ordem crescente, sendo uma string por linha.

Ao todo, são 1 milhão de strings de 6 dígitos.

## 2. Análise do código sequencial

### 2.1 Como o algoritmo funciona

O código sequencial consiste em leitura, momento inicial onde a função load lé os parâmetros e guarda as n strings em um bloco de memória, distribuição, onde a função bucket_sort é executada e cada string é indicada para um balde de acordo com o primeiro caractere, ordenação, onde é executada a função sort e é realizado um insertion sort para orderar as strings dentro de cada balde, e escrita, momento final quando o programa executa a função save, a qual é responsável por imprimir o resuldado da ordenação no arquivo de saída.

### 2.2 Onde está o custo computacional

Ao executar a versão sequencial com o seguintes comando:

```bash
gcc -O2 -pg -fno-inline -static bucketsort.c -o bucketsort_prof
./bucketsort_prof < input > saida.txt
gprof -b -p bucketsort_prof gmon.out
```

foi possível verificar quanto tempo cada função estava levando para concluir sua execução. Nos dados obtidos abaixo, nota-se que a função sort(), onde é feita a comparação entre as strings, é o ponto que mais consome tempo.

Portanto, a função sort() foi onde a paralelização foi aplicada de fato no código.

```text
Flat profile:

Each sample counts as 0.01 seconds.
  %   cumulative   self              self     total           
 time   seconds   seconds    calls   s/call   s/call  name    
 78.57     88.59    88.59                             __strcmp_avx2
 20.78    112.02    23.43        1    23.43    23.43  sort
  0.51    112.59     0.57                             _init
  0.11    112.71     0.12                             __syscall_cancel
  0.02    112.73     0.02                             __vfscanf_internal
  0.01    112.74     0.01        1     0.01     0.01  bucket_sort
  0.01    112.75     0.01                             _IO_file_underflow
  0.01    112.76     0.01                             puts
  0.00    112.76     0.00        1     0.00     0.00  load
  0.00    112.76     0.00        1     0.00     0.01  main
  0.00    112.76     0.00        1     0.00     0.00  save
```

Somando a `__strcmp_avx2` (78,57%), a própria `sort` (20,78%) e a `_init` (0,51%, que corresponde às chamadas que levam até a `strcmp`), **99,86% do tempo de execução está na ordenação dos baldes**. A leitura (`load`, `__vfscanf_internal`, `_IO_file_underflow`), a escrita (`save`, `puts`), as chamadas de sistema (`__syscall_cancel`) e a distribuição nos baldes (`bucket_sort`) somam apenas cerca de **0,14%**.

### 2.3 Um problema no código original

O original reserva exatamente `size / nbuckets` posições para cada balde. Isso só funciona quando todos os baldes recebem a mesma quantidade de strings, como na entrada oficial. Se um balde receber mais, ele escreve no espaço do vizinho e a saída sai errada.

## 3. Estratégia de paralelização

### 3.1 Decomposição

A estratégia de decomposição adotada foi atribuir a cada balde uma thread para realizar a sua ordenação, fazendo com que dessa forma cada balde teria uma thread para executar o sort(), fazendo esta função executada em paralelo. Cada balde virou uma tarefa independente.

### 3.2 Sincronização

Como não houve dados compartilhados por mais de uma thread, não foi necessário utilizar sincronização das threads. Cada balde trabalha com índices separados, usando apenas variáveis locais para a realização da ordenação. O vetor de strings é apenas lido.

A única sincronização que ocorre é a barreira implícita no fim do parallel for, onde todas as threads ficam ordenas antes da escrita da saída.


### 3.3 Balanceamento de carga

A cláusula schedule(dynamic, 1) realiza o balanceamento de carga para garantir que cada balde tenha no máximo uma thread trabalhando nele. Isto serve para que cada thread pegue um balde por vez e pede o próximo balde quando termina o atual e impede de criar mais threads do que baldes.

## 4. Ambiente de testes

```text
== Processador
CPU(s):                                  12
Model name:                              AMD Ryzen 5 5500
Thread(s) per core:                      2
Core(s) per socket:                      6
Socket(s):                               1
L1d cache:                               192 KiB (6 instances)
L2 cache:                                3 MiB (6 instances)
L3 cache:                                16 MiB (1 instance)
== Memoria
               total        used        free      shared  buff/cache   available
Mem:            15Gi       572Mi        14Gi       4.1Mi       191Mi        14Gi
Swap:          4.0Gi          0B       4.0Gi
== Sistema
PRETTY_NAME="Ubuntu 26.04.1 LTS"
6.18.58.1-microsoft-standard-WSL2
== Compilador
gcc (Ubuntu 15.2.0-16ubuntu1) 15.2.0
== OpenMP
#define _OPENMP 201511
```

Resumo do ambiente:

| Item | Valor |
|---|---|
| Processador | AMD Ryzen 5 5500: 6 núcleos físicos e 12 lógicos (SMT, 2 threads por núcleo) |
| Cache | L1d de 32 KiB e L2 de 512 KiB por núcleo; L3 de 16 MiB compartilhada |
| Memória disponível no WSL | 15 GiB |
| Sistema | Ubuntu 26.04.1 LTS no WSL 2 (kernel 6.18.58.1-microsoft-standard-WSL2), sobre Windows 11 |
| Compilador | gcc 15.2.0, com `-O3` (sequencial) e `-O3 -fopenmp` (paralela) |
| OpenMP | 4.5 (`_OPENMP` = 201511) |

## 5. Metodologia

**Entradas utilizadas**

A entrada utilizada para o teste foi a entrada padrão do problema escolhido pelo grupo em sala de aula, no caso, o arquivo input com 1.000.000 de strings em ordem decrescente.

| Arquivo | Strings | Característica | Uso |
|---|---:|---|---|
| `input` | 1.000.000 | entrada oficial, decrescente, 10 baldes de 100.000 | todas as medições de tempo |

Foram realizados bateria de testes de 5 execuções para cada número de threads.

Os teste foram executados com 1 thread (sequencial) e 1 thread (versão paralela) e depois com 2, 3, 4, 5, 6, 8 e 10 threads. Todos os casos com 5 repetições cada.

Foram rodados testes com 1 thread em ambas as versões para garantir que os resultados sequenciais foram de fato feitos por uma thread.

Em função da elaboração do código sequencial, onde cada bucket foi indexado com o primeiro caractere, e foi usada 1 thread para cada bucket, o número máximo de threads foi 10, levando em conta que no input do problema só se encontra strings que se iniciam com os caracteres 0, 1, 2, 3, 4, 5 ,6 ,7, 8 e 9.

**Medição do tempo e métricas**

- **Trecho medido:** o tempo de cada execução é o da chamada à função `bucket_sort`, medido com `clock_gettime(CLOCK_MONOTONIC)` (tempo de relógio). Ele inclui a alocação de memória, a distribuição nos baldes e a ordenação, e não inclui a leitura (`load`) nem a escrita (`save`). As duas versões medem exatamente o mesmo trecho.
- **Número de threads:** definido pela variável de ambiente `OMP_NUM_THREADS`. O código limita esse número à quantidade de baldes.
- **Speedup:** `S(p) = T_seq / T_p`, em que `T_seq` é o tempo médio da versão sequencial original (`bucketsort_seq.c`) e `T_p` é o tempo médio da versão paralela com `p` threads.
- **Eficiência:** `E(p) = S(p) / p`.
- **Variabilidade:** desvio padrão amostral `s` das 5 execuções (divisão por n − 1) e coeficiente de variação `CV = s / média`.
- **Conferência da saída:** em cada execução paralela, o script `testes.sh` compara a saída (com `cmp`) com a da versão sequencial.
- **Automação:** todas as execuções foram feitas pelo script `testes.sh` (seção 9), que grava cada medição em `resultados.csv`, num total de 45 medições.

## 6. Resultados

### 6.1 Tempos, speedup e eficiência

| Versão | Threads | Tempo médio (s) | Desvio padrão (s) | CV | Speedup | Eficiência |
|---|---:|---:|---:|---:|---:|---:|
| Sequencial | 1 | 144,08 | 0,83 | 0,57% | 1,00 | 100% |
| Paralela | 1 | 143,58 | 0,57 | 0,40% | 1,00 | 100% |
| Paralela | 2 | 77,81 | 0,92 | 1,18% | 1,85 | 93% |
| Paralela | 3 | 60,93 | 0,79 | 1,30% | 2,36 | 79% |
| Paralela | 4 | 46,97 | 0,22 | 0,47% | 3,07 | 77% |
| Paralela | 5 | 33,36 | 0,65 | 1,94% | 4,32 | 86% |
| Paralela | 6 | 33,57 | 0,36 | 1,08% | 4,29 | 72% |
| Paralela | 8 | 33,85 | 0,26 | 0,77% | 4,26 | 53% |
| Paralela | 10 | 20,85 | 0,07 | 0,35% | 6,91 | 69% |

Os tempos de cada uma das 45 execuções estão em `resultados.csv`.

### 6.2 Gráfico de speedup

![Speedup medido, limite pelos 10 baldes e speedup ideal](speedup.png)

O gráfico compara o speedup medido com o speedup ideal (linear) e com o limite imposto pela divisão do trabalho em 10 baldes (seção 7.4).

![Tempo, speedup e eficiência em função do número de threads](desempenho.png)

Os três gráficos estão sendo medidos em função do eixo x de número de threads.

### 6.3 Comparação com o limite imposto pelos baldes

Cada thread ordena baldes inteiros, então o tempo total é determinado pela thread que recebe mais baldes: `⌈10 / p⌉`. A coluna "Tempo por balde" divide o tempo médio por esse número e mostra quanto cada balde levou, em média, para ser ordenado.

| Threads | Baldes da thread mais carregada | Speedup máximo | Speedup medido | % do máximo | Tempo por balde (s) | Em relação à sequencial |
|---:|---:|---:|---:|---:|---:|---:|
| 1 (sequencial) | 10 | 1,00 | 1,00 | 100% | 14,41 | — |
| 2 | 5 | 2,00 | 1,85 | 93% | 15,56 | +8% |
| 3 | 4 | 2,50 | 2,36 | 95% | 15,23 | +6% |
| 4 | 3 | 3,33 | 3,07 | 92% | 15,66 | +9% |
| 5 | 2 | 5,00 | 4,32 | 86% | 16,68 | +16% |
| 6 | 2 | 5,00 | 4,29 | 86% | 16,79 | +17% |
| 8 | 2 | 5,00 | 4,26 | 85% | 16,92 | +17% |
| 10 | 1 | 10,00 | 6,91 | 69% | 20,85 | +45% |

## 7. Discussão

### 7.1 Overhead da paralelização

A versão paralela executada com 1 thread levou 143,58 ± 0,57 s, contra 144,08 ± 0,83 s da versão sequencial original. A diferença, de 0,5 s (0,35%), é menor que o desvio padrão das próprias medições, ou seja, não há overhead mensurável da paralelização.

Isso é esperado: a região paralela é criada uma única vez por execução e o laço paralelo tem apenas 10 iterações. O custo de criar as threads e de distribuir as iterações com `schedule(dynamic, 1)` é desprezível perto dos cerca de 14 s que cada balde leva para ser ordenado.

### 7.2 Speedup e eficiência

O melhor resultado foi obtido com 10 threads: o tempo caiu de 144,08 s para 20,85 s, um speedup de 6,91 com eficiência de 69%.

A eficiência não cai de forma contínua com o aumento do número de threads. Ela cai de 93% (2 threads) para 77% (4 threads), sobe para 86% com 5 threads e volta a cair para 72% (6 threads) e 53% (8 threads). Esse comportamento é explicado pela granularidade do problema (seção 7.4).

### 7.3 Variabilidade das medições

Todas as configurações tiveram coeficiente de variação abaixo de 2% (o maior foi 1,94%, com 5 threads), o que indica medições estáveis.

As diferenças entre 5, 6 e 8 threads (33,36 s, 33,57 s e 33,85 s) são da mesma ordem dos desvios padrão dessas configurações (de 0,26 s a 0,65 s). Na prática, as três têm o mesmo desempenho.

### 7.4 Lei de Amdahl e o limite real: granularidade

Pelo perfil do gprof (seção 2.2), a parte sequencial do programa corresponde a cerca de 0,14% do tempo de execução. Pela Lei de Amdahl, `S(p) = 1 / (f + (1 − f) / p)`, com `f = 0,0014`, o speedup máximo seria de 9,88 com 10 threads e de cerca de 714 com um número ilimitado de threads. A parte sequencial, portanto, não explica a diferença entre o speedup medido e o ideal.

O limite real é a **granularidade**: o trabalho está dividido em apenas 10 tarefas (os baldes), todas do mesmo tamanho (100.000 strings). Como cada thread ordena baldes inteiros, o tempo total é o da thread que recebe mais baldes, e o speedup máximo possível é `S_max(p) = 10 / ⌈10 / p⌉` (tabela da seção 6.3). Isso produz um crescimento em degraus:

- com 5, 6 e 8 threads, alguma thread sempre precisa ordenar 2 baldes, então o limite é o mesmo (5,00), e as threads a mais ficam ociosas no fim da execução. Os tempos medidos confirmam isso: as três configurações levaram cerca de 33,5 s;
- a eficiência sobe com 5 threads porque 10 baldes se dividem igualmente entre 5 threads, e cai com 6 e 8 porque parte das threads fica sem trabalho;
- com mais de 10 threads não haveria ganho, por isso o código limita o número de threads ao número de baldes.

Para ultrapassar esse limite, seria preciso dividir o trabalho em mais tarefas, por exemplo usando os dois primeiros caracteres para formar 100 baldes, o que exigiria mudar a forma como o balde de cada string é escolhido.

### 7.5 Outros gargalos e limitações

Mesmo considerando o limite dos baldes, o speedup medido fica entre 85% e 95% do máximo possível até 8 threads, e cai para 69% com 10 threads. A coluna "Tempo por balde" da seção 6.3 mostra por quê: cada balde fica mais lento quando há mais threads trabalhando ao mesmo tempo. Ele leva 14,41 s na versão sequencial, de 15,2 a 15,7 s com 2 a 4 threads (+6% a +9%), de 16,7 a 16,9 s com 5 a 8 threads (+16% a +17%) e 20,85 s com 10 threads (+45%). Como o trabalho de cada balde é sempre o mesmo, a perda vem do hardware e do ambiente:

- **SMT (multithreading simultâneo):** o Ryzen 5 5500 tem 6 núcleos físicos e 12 lógicos. Com 10 threads, pelo menos 4 núcleos físicos executam 2 threads ao mesmo tempo, e essas threads dividem as unidades de execução do núcleo. Como o tempo total é o da thread mais lenta, isso explica o salto de +45% no tempo por balde. Com 8 threads, o efeito aparece menos, provavelmente porque o `schedule(dynamic, 1)` entrega os 2 baldes restantes às threads que terminam primeiro, que tendem a ser as que não dividem núcleo.
- **Frequência e recursos compartilhados:** o processador reduz a frequência de boost quando mais núcleos estão ativos, e todos os núcleos dividem a cache L3 de 16 MiB e o acesso à memória. Isso explica a perda menor, de 6% a 17%, com até 8 threads.
- **WSL 2:** os testes rodaram numa máquina virtual leve sobre o Windows, que mantém processos em segundo plano. Isso pode causar pequenas variações, mas o coeficiente de variação abaixo de 2% indica que o efeito foi pequeno.
- **Algoritmo:** o insertion sort tem custo O(n²), e a entrada em ordem decrescente é o seu pior caso: cada balde de 100.000 strings exige cerca de 5 bilhões de comparações (100.000² / 2). Isso explica os tempos absolutos altos, mas não afeta o speedup, porque as duas versões usam o mesmo algoritmo.
- **Divisão fixa do vetor:** o problema descrito na seção 2.3 continua na versão paralela. Com entradas em que os baldes têm tamanhos diferentes, além de a saída sair errada, duas threads poderiam escrever na mesma região de memória ao mesmo tempo. Os resultados deste relatório valem para entradas balanceadas, como a oficial.

## 8. Conclusão

A paralelização do laço que ordena os baldes, com `#pragma omp parallel for`, reduziu o tempo de ordenação de 144,08 s para 20,85 s com 10 threads: um speedup de 6,91, com eficiência de 69%. Com 1 thread, a versão paralela teve o mesmo desempenho da sequencial, o que mostra que o OpenMP não acrescentou custo mensurável.

O desempenho seguiu o limite imposto pela granularidade de 10 baldes: o speedup cresce em degraus e não melhora entre 5 e 8 threads. A distância restante em relação a esse limite vem principalmente do compartilhamento de núcleos físicos (SMT) e de recursos do processador quando muitas threads estão ativas. Para obter ganhos maiores, seria necessário dividir o trabalho em mais tarefas do que os 10 baldes definidos pelo primeiro caractere.

## 9. Como compilar, executar e reproduzir

**Requisitos:** Linux com gcc e make. Os testes foram feitos no Ubuntu 26.04.1 LTS no WSL 2. Para instalar as ferramentas:

```bash
sudo apt update
sudo apt install build-essential
```

**Comandos do Makefile:**

| Comando | O que faz |
|---|---|
| `make` | compila a versão paralela (`bucketsort`) |
| `make seq` | compila a versão sequencial (`bucketsort_seq`) |
| `make run` | compila e executa a versão paralela com todos os processadores da máquina; a saída vai para `saida.txt` |
| `make run THREADS=4` | compila e executa a versão paralela com o número de threads escolhido |
| `make run_seq` | compila e executa a versão sequencial; a saída vai para `saida_seq.txt` |
| `make testes` | compila as duas versões e executa a bateria de testes |
| `make clean` | apaga os executáveis e as saídas (o `resultados.csv` é mantido) |

Cada execução mostra no terminal o tempo de ordenação. A versão paralela também mostra o número de threads usado e o número de processadores da máquina.

**Para reproduzir os resultados deste relatório:**

```bash
REPETICOES=5 make testes
```

O script executa a versão sequencial e a paralela com 1, 2, 3, 4, 5, 6, 8 e 10 threads, 5 vezes cada. Ao final, mostra o resumo com tempo médio, speedup e eficiência e grava todas as medições em `resultados.csv`. Na máquina descrita na seção 4, a bateria completa leva cerca de 50 minutos. Também é possível escolher as quantidades de threads, por exemplo com `LISTA="1 2 4" make testes`.

## Arquivos

| Arquivo | Descrição |
|---|---|
| `bucketsort.c` | versão paralela, com OpenMP |
| `bucketsort_seq.c` | versão sequencial original, com a mesma medição de tempo |
| `Makefile` | compilação, execução e testes |
| `D` | script de execução, que chama `./bucketsort` |
| `input` | entrada oficial (1.000.000 de strings) |
| `testes.sh` | bateria de testes: tempos, speedup e eficiência |
| `resultados.csv` | todas as 45 medições individuais |
| `speedup.png` | gráfico de speedup (seção 6.2) |
| `README.md` | este relatório |

## Atribuições dos membros do grupo

Angelo: 
- Descrição do problema e análise do código sequencial (onde está o custo computacional)
- Estratégia de paralelização (decomposição, sincronização, balanceamento de carga) 
- Ambiente de testes (CPU, nº de núcleos, memória, compilador e flags) 

Henrique:
- Discussão dos resultados e limitações (ex.: Lei de Amdahl, gargalos, overhead)

João Victor:
- Metodologia: entradas usadas, nº de execuções (mínimo 5), média e desvio padrão 
- Tabela e gráfico de tempo/speedup/eficiência para 1, 2, 4, 8... threads/processos

## Uso de LLM

Claude Opus 5.5 Extra

A LLM foi usada para tirar dúvidas conceituais, dúvidas do código da linguagem C, dúvidas sobre execução, auxiliar na leitura e compreensão do código estudado, validação de corretude do código paralelo, geração do ambiente de testes e elaboração de trechos do texto do relatório.


Prompts:
- Explique para mim este código em linguagem C. (código sequencial)

- Comente cada linha do código, explicando o que cada linha faz.

- Como eu consigo registrar em print o tempo de execução?

- Para calcular o speedup, é melhor usar o tempo real ou o tempo de processamento?

- Como eu uso a variável de ambiente OMP_NUM_THREADS no código c?

- Como eu consigo usar o comando nproc no código c?

- Estou com um problema.
O número de threads que eu configuro na variável de ambiente não aparece corretamente no final da execução, pois aparece um número errado.
Código e cópia do erro

- Como eu faço as instruções de compilação e execução no Makefile?

- Como eu faço os testes e o speedup com o código sequencial?

- Como eu rodo o teste?

- Complemente o meu relatório (README.md) como o dados calculados


