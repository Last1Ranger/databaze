using System.Data;

namespace LibraryApp;

internal sealed class Editor : Form
{
    readonly TableLayoutPanel layout = new() { Dock=DockStyle.Fill, AutoSize=true, ColumnCount=2 };
    readonly TextBox title = new(), first = new(), last = new();
    readonly ComboBox author = new(), genre = new();
    readonly NumericUpDown price = new() { Maximum=99999999, DecimalPlaces=2 };
    readonly NumericUpDown year = new() { Maximum=9999 };
    readonly CheckBox available = new() { Checked=true };
    readonly bool authors;
    readonly DataRow? row;

    void Field(string label, Control control)
    {
        int i=layout.RowCount++;
        layout.Controls.Add(new Label { Text=label, AutoSize=true, Anchor=AnchorStyles.Left },0,i);
        control.Dock=DockStyle.Fill;
        layout.Controls.Add(control,1,i);
    }
    internal static ComboBox Bind(ComboBox box, DataTable source)
    {
        box.DropDownStyle=ComboBoxStyle.DropDownList;
        box.DisplayMember="label";
        box.ValueMember="id";
        box.DataSource=source;
        return box;
    }

    public Editor(bool authors, DataRow? row)
    {
        this.authors=authors;
        this.row=row;
        Text=(row==null?"Добавить":"Изменить")+(authors?" автора":" книгу");
        StartPosition=FormStartPosition.CenterParent;
        Width=480; Height=360; Padding=new Padding(12);
        Controls.Add(layout);
        if (authors)
        {
            first.Text=row?["first_name"].ToString();
            last.Text=row?["last_name"].ToString();
            Field("Имя",first); Field("Фамилия",last);
        }
        else
        {
            title.Text=row?["title"].ToString(); Field("Название",title);
            Field("Автор",Bind(author,Database.Read("SELECT id,last_name || ' ' || first_name AS label FROM authors ORDER BY label,id")));
            Field("Жанр",Bind(genre,Database.Read("SELECT 0 AS id,'Без жанра' AS label UNION ALL SELECT id,name FROM genres ORDER BY id")));
            if(row!=null)
            {
                author.SelectedValue=row["author_id"];
                genre.SelectedValue=row.IsNull("genre_id")?0:row["genre_id"];
                price.Value=Convert.ToDecimal(row["price"]);
                available.Checked=(bool)row["available"];
            }
            Field("Цена",price); Field("В наличии",available);
        }
        string key=authors?"birth_year":"year_published";
        if(row!=null && !row.IsNull(key)) year.Value=Convert.ToInt32(row[key]);
        Field("Год (0 — неизвестен)",year);
        var save=new Button { Text="Сохранить",AutoSize=true };
        var cancel=new Button { Text="Отмена",DialogResult=DialogResult.Cancel };
        layout.Controls.Add(cancel);layout.Controls.Add(save);
        AcceptButton=save; CancelButton=cancel;
        save.Click+=(_,_)=>{
            try { Save(); DialogResult=DialogResult.OK; }
            catch(Exception e) { MessageBox.Show(this,e.Message,"Сохранение"); }
        };
    }
    void Save()
    {
        object? y=year.Value==0?null:(int)year.Value;
        if(authors)
        {
            if(first.Text.Trim()=="" || last.Text.Trim()=="") throw new FormatException("Введите имя и фамилию.");
            Database.Execute(row==null
                ? "INSERT INTO authors(first_name,last_name,birth_year) VALUES(@first,@last,@year)"
                : "UPDATE authors SET first_name=@first,last_name=@last,birth_year=@year WHERE id=@id",
                ("first",first.Text.Trim()),("last",last.Text.Trim()),("year",y),("id",row?["id"]));
        }
        else
        {
            if(title.Text.Trim()=="" || author.SelectedValue==null) throw new FormatException("Введите название и выберите автора.");
            Database.Execute(row==null
                ? "INSERT INTO books(title,author_id,genre_id,price,year_published,available) VALUES(@title,@author,@genre,@price,@year,@available)"
                : "UPDATE books SET title=@title,author_id=@author,genre_id=@genre,price=@price,year_published=@year,available=@available WHERE id=@id",
                ("title",title.Text.Trim()),("author",author.SelectedValue),("genre",Equals(genre.SelectedValue,0)?null:genre.SelectedValue),
                ("price",price.Value),("year",y),("available",available.Checked),("id",row?["id"]));
        }
    }
}
