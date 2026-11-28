#include <QtWidgets>
#include <QtSql>
#include <QtPrintSupport/QPrinter>
#include <memory>

class Catalog : public QMainWindow {
    QSqlDatabase db;
    QComboBox tables;
    QLineEdit filter;
    QTableView grid;
    QListView names;
    QLabel photo;
    QSortFilterProxyModel visible;
    QSqlTableModel rows;
    bool secondary;

    void error(const QString &message) { QMessageBox::warning(this, "Каталог", message); }
    bool products() const { return tables.currentText().section('.', -1).remove(']').compare("product", Qt::CaseInsensitive)==0; }
    int selected() const { return visible.mapToSource(grid.currentIndex()).row(); }

    void loadTables() {
        QSqlQuery q(db);
        if (!q.exec("SELECT TABLE_NAME FROM INFORMATION_SCHEMA.TABLES "
                    "WHERE TABLE_SCHEMA='dbo' AND TABLE_TYPE='BASE TABLE' ORDER BY TABLE_NAME")) {
            error(q.lastError().text()); return;
        }
        tables.clear();
        while (q.next()) tables.addItem(q.value(0).toString());
        int product = tables.findText("product");
        if (product >= 0) tables.setCurrentIndex(product);
        refresh();
    }

    void refresh() {
        if (!db.isOpen() || tables.currentText().isEmpty()) return;
        rows.setTable(db.driver()->escapeIdentifier(tables.currentText(), QSqlDriver::TableName));
        if (!rows.select()) { error(rows.lastError().text()); return; }
        while (rows.canFetchMore()) rows.fetchMore();
        grid.hideColumn(0);
        int name = rows.fieldIndex("name");
        names.setModelColumn(qMax(0,name));
        visible.setFilterKeyColumn(name);
        grid.resizeColumnsToContents();
        updatePhoto();
        statusBar()->showMessage(QString("Записей: %1").arg(visible.rowCount()));
    }

    void login() {
        bool ok;
        QString dsn=QInputDialog::getText(this,"Подключение ODBC","DSN или строка подключения",
                          QLineEdit::Normal,qEnvironmentVariable("CATALOG_DSN","QtCatalog"),&ok);
        if (!ok) return;
        QString user=QInputDialog::getText(this,"Подключение","Пользователь (пусто для системного входа)",
                                           QLineEdit::Normal,{},&ok);
        if (!ok) return;
        QString password;
        if (!user.isEmpty()) {
            password=QInputDialog::getText(this,"Подключение","Пароль",QLineEdit::Password,{},&ok);
            if (!ok) return;
        }
        disconnectDb();
        db.setDatabaseName(dsn);
        if (!db.open(user,password)) { error(db.lastError().text()); return; }
        loadTables();
    }

    void disconnectDb() {
        rows.clear(); tables.clear(); photo.clear(); db.close();
        statusBar()->showMessage("Соединение закрыто");
    }

    void updatePhoto() {
        int row=selected();
        photo.clear();
        if (!products() || row<0) return;
        QString path=rows.record(row).value("imagePath").toString();
        if (!path.isEmpty()) photo.setPixmap(QPixmap(path).scaled(160,120,Qt::KeepAspectRatio,Qt::SmoothTransformation));
    }

    void edit(bool insert) {
        if (!db.isOpen() || tables.count()==0 || (!insert && selected()<0)) return;
        int row=selected();
        QSqlRecord rec=insert ? rows.record() : rows.record(row);
        QDialog dialog(this);
        dialog.setWindowTitle(insert ? "Добавление записи" : "Изменение записи");
        QFormLayout form(&dialog);
        QVector<std::function<QVariant()>> values(rec.count());
        for (int i=0;i<rec.count();++i) {
            QString key=rec.fieldName(i);
            QVariant value=rec.value(i);
            if (key.compare("id",Qt::CaseInsensitive)==0 || rec.field(i).isAutoValue()) {
                rec.setGenerated(i,false); continue;
            }
            if (products() && key.compare("catID",Qt::CaseInsensitive)==0) {
                auto box=new QComboBox;
                QSqlQuery q("SELECT id,name FROM category ORDER BY name",db);
                if (q.lastError().isValid()) { error(q.lastError().text()); return; }
                while(q.next()) box->addItem(q.value(1).toString(),q.value(0));
                if (!insert) box->setCurrentIndex(box->findData(value));
                form.addRow("Категория",box); values[i]=[box]{return box->currentData();};
            } else if (key.compare("deliveryDate",Qt::CaseInsensitive)==0) {
                auto date=new QDateEdit;
                date->setCalendarPopup(true);
                date->setMinimumDate(QDate::currentDate());
                date->setDate(insert ? QDate::currentDate() : qMax(value.toDate(),QDate::currentDate()));
                form.addRow("Дата поставки",date);
                // Старую дату сохраняем при редактировании других полей.
                values[i]=[date,value,insert]()->QVariant{
                    if (!insert && value.toDate()<QDate::currentDate() && !date->property("changed").toBool()) return value;
                    return date->date();
                };
                connect(date,&QDateEdit::dateChanged,date,[date]{date->setProperty("changed",true);});
            } else if (key.compare("price",Qt::CaseInsensitive)==0) {
                auto price=new QDoubleSpinBox; price->setRange(0,99999999.99); price->setValue(value.toDouble());
                form.addRow("Цена",price); values[i]=[price]{return QVariant(price->value());};
            } else {
                auto field=new QLineEdit(value.toString());
                if (key.compare("imagePath",Qt::CaseInsensitive)==0) {
                    auto pick=field->addAction(style()->standardIcon(QStyle::SP_DirOpenIcon),QLineEdit::TrailingPosition);
                    connect(pick,&QAction::triggered,&dialog,[&,field]{
                        QString path=QFileDialog::getOpenFileName(&dialog,"Изображение",{},"Images (*.png *.jpg *.jpeg *.bmp)");
                        if (!path.isEmpty()) field->setText(path);
                    });
                }
                form.addRow(key,field); values[i]=[field]{return QVariant(field->text());};
            }
        }
        QDialogButtonBox buttons(QDialogButtonBox::Save|QDialogButtonBox::Cancel);
        form.addRow(&buttons);
        connect(&buttons,&QDialogButtonBox::accepted,&dialog,&QDialog::accept);
        connect(&buttons,&QDialogButtonBox::rejected,&dialog,&QDialog::reject);
        if (dialog.exec()!=QDialog::Accepted) return;
        for (int i=0;i<values.size();++i) if (values[i]) rec.setValue(i,values[i]());
        bool ok=insert ? rows.insertRecord(-1,rec) : rows.setRecord(row,rec);
        if (!ok || !rows.submitAll()) { error(rows.lastError().text()); rows.revertAll(); }
        refresh();
    }

    void erase() {
        int row=selected();
        if (row<0 || QMessageBox::question(this,"Удаление","Удалить выбранную запись?")!=QMessageBox::Yes) return;
        if (!rows.removeRow(row) || !rows.submitAll()) { error(rows.lastError().text()); rows.revertAll(); }
        refresh();
    }

    void report(bool pdf) {
        if (!db.isOpen()) return;
        QString path=QFileDialog::getSaveFileName(this,"Сохранить отчёт",tables.currentText()+(pdf?".pdf":".html"),
                                                   pdf?"PDF (*.pdf)":"Документ для Word (*.html)");
        if (path.isEmpty()) return;
        QString html="<html><meta charset='utf-8'><h1>"+tables.currentText().toHtmlEscaped()+"</h1><table border='1'><tr>";
        for(int c=1;c<visible.columnCount();++c)
            html+="<th>"+visible.headerData(c,Qt::Horizontal).toString().toHtmlEscaped()+"</th>";
        html+="</tr>";
        for(int r=0;r<visible.rowCount();++r) {
            html+="<tr>";
            for(int c=1;c<visible.columnCount();++c)
                html+="<td>"+visible.index(r,c).data().toString().toHtmlEscaped()+"</td>";
            html+="</tr>";
        }
        html+="</table></html>";
        if(pdf) {
            QPrinter printer(QPrinter::HighResolution); printer.setOutputFormat(QPrinter::PdfFormat);
            printer.setOutputFileName(path);
            QTextDocument doc;doc.setHtml(html);doc.print(&printer);
            if (!QFileInfo(path).size()) error("Не удалось записать PDF");
        } else {
            QSaveFile file(path);
            QByteArray data=html.toUtf8();
            if (!file.open(QIODevice::WriteOnly) || file.write(data)!=data.size() || !file.commit()) error(file.errorString());
#ifdef Q_OS_WIN
            else QProcess::startDetached("winword.exe", {QDir::toNativeSeparators(path)});
#endif
        }
    }

    void chart() {
        QSqlQuery q(db);
        if (!q.exec("SELECT c.name, COUNT(p.id) FROM category c LEFT JOIN product p ON p.catID=c.id "
                    "GROUP BY c.id,c.name ORDER BY c.name")) {error(q.lastError().text()); return;}
        QVector<QPair<QString,int>> points;
        int maxCount=1;
        while(q.next()) {points.append({q.value(0).toString(),q.value(1).toInt()});maxCount=qMax(maxCount,points.last().second);}
        QDialog dialog(this); dialog.setWindowTitle("Число товаров по категориям");
        QVBoxLayout layout(&dialog); QGraphicsScene scene; QGraphicsView view(&scene);
        int y=0;
        for(const auto &point:points) {
            scene.addText(point.first)->setPos(0,y);
            qreal width=240.0*point.second/maxCount;
            scene.addRect(145,y+4,width,17,QPen(Qt::NoPen),QBrush(QColor("#307a83")));
            scene.addText(QString::number(point.second))->setPos(150+width,y); y+=28;
        }
        layout.addWidget(&view);dialog.resize(520,330);dialog.exec();
    }

public:
    Catalog(QSqlDatabase database,bool child=false) : db(database),rows(nullptr,db),secondary(child) {
        setWindowTitle(child?"Редактор таблиц":"Каталог товаров");
        auto central=new QWidget;setCentralWidget(central);
        auto layout=new QVBoxLayout(central);
        auto bar=new QHBoxLayout;layout->addLayout(bar);
        bar->addWidget(&tables);bar->addWidget(&filter);
        filter.setPlaceholderText("Фильтр по названию");filter.setClearButtonEnabled(true);
        filter.setContextMenuPolicy(Qt::CustomContextMenu);
        connect(&filter,&QWidget::customContextMenuRequested,this,[this](QPoint p){
            std::unique_ptr<QMenu> menu(filter.createStandardContextMenu());
            menu->addAction("Очистить",&filter,&QLineEdit::clear);menu->exec(filter.mapToGlobal(p));
        });
        visible.setSourceModel(&rows);visible.setFilterCaseSensitivity(Qt::CaseInsensitive);
        rows.setEditStrategy(QSqlTableModel::OnManualSubmit);
        grid.setModel(&visible);grid.setSortingEnabled(true);grid.setSelectionBehavior(QAbstractItemView::SelectRows);
        grid.setEditTriggers(QAbstractItemView::NoEditTriggers);layout->addWidget(&grid);
        names.setModel(&visible);names.setMaximumHeight(95);
        auto detail=new QHBoxLayout;layout->addLayout(detail);detail->addWidget(&names);detail->addWidget(&photo);
        connect(&names,&QListView::clicked,this,[this](QModelIndex i){grid.selectRow(i.row());});
        connect(grid.selectionModel(),&QItemSelectionModel::currentRowChanged,this,[this]{updatePhoto();});
        connect(&filter,&QLineEdit::textChanged,this,[this](const QString &s){
            visible.setFilterFixedString(s);statusBar()->showMessage(QString("Записей: %1").arg(visible.rowCount()));
        });
        connect(&tables,&QComboBox::currentTextChanged,this,[this]{refresh();});
        auto menu=menuBar()->addMenu("Данные");
        if (!secondary) {
            menu->addAction("Подключиться",this,[this]{login();});
            menu->addAction("Отключиться",this,[this]{disconnectDb();});
        }
        menu->addAction("Обновить",this,[this]{refresh();},QKeySequence::Refresh);
        auto add=menu->addAction("Добавить",this,[this]{edit(true);},QKeySequence("Ctrl+N"));
        auto change=menu->addAction("Изменить",this,[this]{edit(false);},QKeySequence("F2"));
        auto remove=menu->addAction("Удалить",this,[this]{erase();},QKeySequence::Delete);
        grid.addActions({add,change,remove});grid.setContextMenuPolicy(Qt::ActionsContextMenu);
        if(!secondary) menu->addAction("Отдельный редактор",this,[this]{
            if(!db.isOpen()) return;
            Catalog editor(db,true); QDialog dialog(this); QVBoxLayout content(&dialog);
            content.addWidget(&editor);dialog.resize(800,500);dialog.exec();editor.setParent(nullptr);refresh();
        });
        auto output=menuBar()->addMenu("Отчёт");
        output->addAction("PDF",this,[this]{report(true);});
        output->addAction("Таблица для Word",this,[this]{report(false);});
        output->addAction("График",this,[this]{chart();});
        resize(860,540);if(db.isOpen())loadTables();
    }
};

int main(int argc,char **argv) {
    QApplication app(argc,argv);
    Catalog window(QSqlDatabase::addDatabase("QODBC"));
    window.show();return app.exec();
}
