CPUCPP    = gcc
CPPFLAGS  = -O3 -fopenmp
DEFS      =  
INCLUDES  = -I.
LIBDIR    = -L/usr/lib 
LIBS      =  
LINK      =  $(LIBDIR) $(LIBS)
CPU_COMPILE_CPP = $(CPUCPP) $(DEFS) $(INCLUDES) $(CPPFLAGS)

# Numero de threads padrao (para trocar: make run THREADS=THREADS=numero especificado)
THREADS = $(shell nproc)

# Compila o programa versao paralela
all:
	$(CPU_COMPILE_CPP)  bucketsort.c  $(LINK) -o bucketsort

# Compila a versao sequencial (mesmas opcoes, sem OpenMP)
seq:
	$(CPU_COMPILE_CPP)  bucketsort_seq.c  $(LINK) -o bucketsort_seq

# Executa o programa versao paralela
run:
	OMP_NUM_THREADS=$(THREADS) ./D < input > saida.txt

#Executa a versao sequencial
run_seq:
	./bucketsort_seq < input > saida_seq.txt

# Compila as duas versoes e roda todos os testes de speedup
testes: all seq
	bash testes.sh

# Apaga os executaveis e as saidas (o resultados.csv fica guardado)
clean:
	rm -f bucketsort bucketsort_seq saida.txt saida_seq.txt

# Como usar:

# make: compila
# make run: compila e executa com o numero maximo de threads do sistema que estiver executando.
# make run THREADS=numero especificado: compila e executa com o número de threads especificado
# make clean: apaga o executavel e o saida.txt