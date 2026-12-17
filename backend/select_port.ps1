# Busca un puerto libre dentro del rango reservado para desarrollo GISAM.
# Evita tanto el puerto fijo 8000 como los puertos efimeros que pueden activar
# reglas de firewall inesperadas en Windows.
$startPort = 8000
$endPort = 8999
foreach ($port in $startPort..$endPort) {
    $listener = [System.Net.Sockets.TcpListener]::new([System.Net.IPAddress]::Any, $port)
    try {
        $listener.Start()
        Write-Output $port
        exit 0
    }
    catch {
        # El puerto ya esta ocupado; probar el siguiente sin detener el lanzador.
    }
    finally {
        $listener.Stop()
    }
}
[Console]::Error.WriteLine("No hay puertos libres entre $startPort y $endPort.")
exit 1
