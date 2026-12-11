for i = 1, #arg do local f, e = loadfile(arg[i]); print(f and "OK  " or "FAIL", arg[i], e or "") end
