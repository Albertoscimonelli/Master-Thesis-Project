%IMPOSTA_PERCORSI  Aggiunge al path di MATLAB le cartelle delle funzioni e dei test.
%   La chiamano MAIN.m e MAIN2.m. Va eseguita a mano (dalla cartella
%   principale) prima di usare una singola funzione o un test.
function imposta_percorsi()
    radice = fileparts(mfilename('fullpath'));
    addpath(genpath(fullfile(radice, 'funzioni')), fullfile(radice, 'test'));
end
