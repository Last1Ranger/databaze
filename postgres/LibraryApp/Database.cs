using System.Data;
using Npgsql;

namespace LibraryApp;

internal static class Database
{
    static string ConnectionString => Environment.GetEnvironmentVariable("LIBRARY_DB")
        ?? throw new InvalidOperationException("Задайте строку подключения в LIBRARY_DB.");
    public static NpgsqlCommand Command(string sql, params (string Name, object? Value)[] args)
    {
        var cmd = new NpgsqlCommand(sql);
        foreach (var (name, value) in args)
            cmd.Parameters.AddWithValue(name, value ?? DBNull.Value);
        return cmd;
    }
    public static DataTable Read(string sql, params (string, object?)[] args)
    {
        using var db = new NpgsqlConnection(ConnectionString);
        using var cmd = Command(sql,args);
        cmd.Connection = db;
        db.Open();
        using var reader = cmd.ExecuteReader();
        var table = new DataTable();
        table.Load(reader);
        return table;
    }
    public static void Execute(string sql, params (string, object?)[] args)
    {
        using var db = new NpgsqlConnection(ConnectionString);
        using var cmd = Command(sql,args);
        cmd.Connection = db;
        db.Open();
        if (cmd.ExecuteNonQuery() == 0)
            throw new InvalidOperationException("Запись уже удалена. Обновите список.");
    }
}
