#!/bin/bash
# Testes de desempenho: versao sequencial x versao paralela
# Uso: make testes   (ou: bash testes.sh)
# Precisa de bucketsort_seq (sequencial) e bucketsort (paralela) ja compilados.

REPETICOES=${REPETICOES:-5}           # quantas vezes cada configuracao roda
LISTA=${LISTA:-"1 2 3 4 5 6 8 10"}    # quantidades de threads testadas
ENTRADA=${ENTRADA:-input}
CSV=resultados.csv

# Roda um programa com a entrada, grava a saida em saida.txt
# e devolve so o numero da linha "Tempo de ordenacao: X s"
medir() {
    "$@" < "$ENTRADA" 2>&1 > saida.txt | awk '/Tempo de ordenacao/ {print $4}'
}

echo "versao,threads,repeticao,tempo_s" > "$CSV"

echo "== Versao sequencial"
for r in $(seq "$REPETICOES"); do
    t=$(medir ./bucketsort_seq)
    cp saida.txt saida_seq.txt        # saida de referencia para conferir a paralela
    echo "sequencial,1,$r,$t" >> "$CSV"
    echo "  repeticao $r: $t s"
done

echo "== Versao paralela"
for p in $LISTA; do
    for r in $(seq "$REPETICOES"); do
        t=$(medir env OMP_NUM_THREADS="$p" ./bucketsort)
        if cmp -s saida.txt saida_seq.txt; then ok="saida ok"; else ok="SAIDA DIFERENTE DA SEQUENCIAL!"; fi
        echo "paralela,$p,$r,$t" >> "$CSV"
        echo "  $p thread(s), repeticao $r: $t s ($ok)"
    done
done

# Resumo: media de cada configuracao, speedup e eficiencia
echo
echo "== Resumo (media de $REPETICOES execucoes)"
awk -F, 'NR > 1 {
    chave = $1 "," $2
    soma[chave] += $4; n[chave]++
    if (!(chave in visto)) { ordem[++k] = chave; visto[chave] = 1 }
}
END {
    tseq = soma["sequencial,1"] / n["sequencial,1"]
    printf "%-11s %7s %10s %8s %11s\n", "versao", "threads", "tempo(s)", "speedup", "eficiencia"
    for (i = 1; i <= k; i++) {
        split(ordem[i], c, ",")
        media = soma[ordem[i]] / n[ordem[i]]
        printf "%-11s %7d %10.3f %8.2f %10.0f%%\n", c[1], c[2], media, tseq / media, 100 * tseq / media / c[2]
    }
}' "$CSV"
echo
echo "Todas as medicoes ficaram em $CSV"
