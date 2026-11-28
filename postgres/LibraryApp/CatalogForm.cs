using System.Data;
using System.Globalization;
using System.Text;
using Microsoft.VisualBasic.FileIO;
using Npgsql;

namespace LibraryApp;

internal sealed class CatalogForm : Form
{
    readonly bool authors;
    readonly DataGridView grid=new() { Dock=DockStyle.Fill,ReadOnly=true,AllowUserToAddRows=false,
        MultiSelect=false,SelectionMode=DataGridViewSelectionMode.FullRowSelect,AutoSizeColumnsMode=DataGridViewAutoSizeColumnsMode.Fill };
    readonly FlowLayoutPanel bar=new() { Dock=DockStyle.Top,AutoSize=true };
    readonly TextBox search=new() { PlaceholderText="Название или автор",Width=160 };
    readonly ComboBox genre=new() { Width=130 };
    readonly ToolStripStatusLabel status=new();
    string sort="id";
    bool desc;
    static readonly Dictionary<string,string> Labels=new() {
        ["id"]="Код",["title"]="Название",["author"]="Автор",["genre"]="Жанр",["price"]="Цена",
        ["year_published"]="Год",["available"]="В наличии",["first_name"]="Имя",["last_name"]="Фамилия",["birth_year"]="Год рождения"
    };
    public CatalogForm(bool authors)
    {
        this.authors=authors;
        Text=authors?"Авторы":"Библиотека"; Width=1080; Height=570;
        var bottom=new StatusStrip(); bottom.Items.Add(status);
        Controls.Add(grid);Controls.Add(bar);Controls.Add(bottom);
        if(!authors) { bar.Controls.Add(search);bar.Controls.Add(genre); }
        Button("Добавить",()=>Edit(null));
        Button("Изменить",()=>Edit(Selected()));
        Button("Удалить",Delete);
        Button("Обновить",Reload);
        if(!authors)
        {
            Button("Авторы",()=>{using var form=new CatalogForm(true);form.ShowDialog(this);Reload();});
            Button("Импорт CSV",Import);
            Button("Экспорт CSV",Export);
        }
        Shown+=(_,_)=>Guard(()=>{
            if(!authors)
            {
                Editor.Bind(genre,Database.Read("SELECT 0 AS id,'Все жанры' AS label UNION ALL SELECT id,name FROM genres ORDER BY id"));
                genre.SelectedIndexChanged+=(_,_)=>Guard(Reload);
                search.TextChanged+=(_,_)=>Guard(Reload);
            }
            Reload();
        });
        grid.ColumnHeaderMouseClick+=(_,e)=>Guard(()=>{
            string key=grid.Columns[e.ColumnIndex].DataPropertyName;
            if(!Labels.ContainsKey(key)) return;
            desc=sort==key && !desc;sort=key;Reload();
        });
    }
    void Guard(Action action)
    {
        try {action();}
        catch(Exception e){MessageBox.Show(this,e.Message,Text,MessageBoxButtons.OK,MessageBoxIcon.Warning);}
    }
    void Button(string text,Action action)
    {
        var button=new Button{Text=text,AutoSize=true};bar.Controls.Add(button);
        button.Click+=(_,_)=>Guard(action);
    }
    DataRow Selected() => (grid.CurrentRow?.DataBoundItem as DataRowView)?.Row
        ?? throw new InvalidOperationException("Выберите запись.");
    void Edit(DataRow? row)
    {
        using var editor=new Editor(authors,row);
        if(editor.ShowDialog(this)==DialogResult.OK) Reload();
    }
    void Delete()
    {
        DataRow row=Selected();
        if(MessageBox.Show(this,"Удалить выбранную запись?","Удаление",MessageBoxButtons.YesNo)!=DialogResult.Yes) return;
        Database.Execute(authors?"DELETE FROM authors WHERE id=@id":"DELETE FROM books WHERE id=@id",("id",row["id"]));
        Reload();
    }
    const string FromBooks=" FROM books b JOIN authors a ON a.id=b.author_id LEFT JOIN genres g ON g.id=b.genre_id ";
    const string Filter=" WHERE (@g=0 OR b.genre_id=@g) AND (b.title ILIKE @s OR concat_ws(' ',a.first_name,a.last_name) ILIKE @s) ";
    void Reload()
    {
        string order=" ORDER BY \""+sort+"\""+(desc?" DESC":" ASC")+", 1";
        var args=new (string,object?)[]{("g",genre.SelectedValue??0),("s","%"+search.Text+"%")};
        var table=authors?Database.Read("SELECT id,first_name,last_name,birth_year FROM authors"+order)
            :Database.Read("SELECT b.id,b.title,concat_ws(' ',a.first_name,a.last_name) AS author,g.name AS genre,"+
                "b.price,b.year_published,b.available,b.author_id,b.genre_id"+FromBooks+Filter+order,args);
        grid.DataSource=table;
        foreach(DataGridViewColumn col in grid.Columns)
        {
            col.Visible=Labels.TryGetValue(col.DataPropertyName,out var label);
            col.HeaderText=label??col.Name;
            col.SortMode=DataGridViewColumnSortMode.Programmatic;
        }
        grid.Columns[sort]!.HeaderCell.SortGlyphDirection=desc?SortOrder.Descending:SortOrder.Ascending;
        if(authors) {status.Text=$"Авторов: {table.Rows.Count}";return;}
        var stats=Database.Read("SELECT count(*),coalesce(round(avg(price),2),0),count(*) FILTER(WHERE available)"+FromBooks+Filter,args).Rows[0];
        status.Text=$"Книг: {stats[0]}     Средняя цена: {stats[1]}     В наличии: {stats[2]}";
    }
    static readonly string[] CsvFields={"title","author_id","genre_id","price","year_published","available"};
    void Export()
    {
        using var dialog=new SaveFileDialog{Filter="CSV (*.csv)|*.csv",FileName="books.csv"};
        if(dialog.ShowDialog(this)!=DialogResult.OK)return;
        using var writer=new StreamWriter(dialog.FileName,false,new UTF8Encoding(true));
        writer.WriteLine(string.Join(";",CsvFields));
        foreach(DataRow row in ((DataTable)grid.DataSource!).Rows)
            writer.WriteLine(string.Join(";",CsvFields.Select(k=>"\""+Convert.ToString(row[k],CultureInfo.InvariantCulture)?.Replace("\"","\"\"")+"\"")));
    }
    void Import()
    {
        using var dialog=new OpenFileDialog{Filter="CSV (*.csv)|*.csv"};
        if(dialog.ShowDialog(this)!=DialogResult.OK)return;
        using var parser=new TextFieldParser(dialog.FileName,Encoding.UTF8,true) { HasFieldsEnclosedInQuotes=true };
        parser.SetDelimiters(";");
        if(!(parser.ReadFields()??Array.Empty<string>()).SequenceEqual(CsvFields))
            throw new FormatException("Ожидаются столбцы "+string.Join(";",CsvFields));
        int added=0,skipped=0;
        while(!parser.EndOfData)
        {
            try
            {
                var f=parser.ReadFields();
                if(f==null || f.Length!=6) throw new FormatException();
                Database.Execute("INSERT INTO books(title,author_id,genre_id,price,year_published,available) VALUES(@t,@a,@g,@p,@y,@v)",
                    ("t",f[0]),("a",int.Parse(f[1])),("g",f[2]==""?null:int.Parse(f[2])),
                    ("p",decimal.Parse(f[3],NumberStyles.AllowDecimalPoint|NumberStyles.AllowLeadingSign,CultureInfo.InvariantCulture)),
                    ("y",f[4]==""?null:int.Parse(f[4])),("v",bool.Parse(f[5])));
                added++;
            }
            catch(Exception e) when(e is FormatException or OverflowException or MalformedLineException ||
                e is PostgresException pg && (pg.SqlState.StartsWith("22") || pg.SqlState.StartsWith("23"))) {skipped++;}
        }
        Reload();MessageBox.Show(this,$"Добавлено: {added}. Пропущено: {skipped}.","Импорт");
    }
}
