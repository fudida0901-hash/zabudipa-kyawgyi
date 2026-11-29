import { BadRequestException, ConflictException, Injectable } from '@nestjs/common';
import { Prisma, StockMovementType } from '@prisma/client';
import path from 'node:path';

import { AuthenticatedUser } from '../auth/auth.types';
import { PrismaService } from '../prisma/prisma.service';
import {
  DailyReportResponse,
  MonthlyReportResponse,
  ReportDailySummary,
  ReportPackagingBreakdown,
  ReportPriceHistory,
  ReportProductBreakdown,
  ReportResponse,
  ReportTransaction,
} from './reports.types';

interface ReportPeriod {
  start: Date;
  end: Date;
  label: string;
  period: 'DAILY' | 'MONTHLY';
}

interface ExportFile {
  buffer: Buffer;
  contentType: string;
  fileName: string;
}

@Injectable()
export class ReportsService {
  constructor(private readonly prisma: PrismaService) {}

  async daily(user: AuthenticatedUser, date?: string): Promise<DailyReportResponse> {
    const period = this.dailyPeriod(date ?? this.formatDate(new Date()));
    return this.buildReport(user, period) as Promise<DailyReportResponse>;
  }

  async monthly(user: AuthenticatedUser, month?: string): Promise<MonthlyReportResponse> {
    const period = this.monthlyPeriod(month ?? this.formatMonth(new Date()));
    return this.buildReport(user, period) as Promise<MonthlyReportResponse>;
  }

  async exportReport(user: AuthenticatedUser, type: string, format: string, date?: string, month?: string): Promise<ExportFile> {
    const normalizedFormat = format.toLowerCase();
    if (!['csv', 'xlsx', 'pdf'].includes(normalizedFormat)) throw new BadRequestException('Export format must be csv, xlsx, or pdf.');
    const report = type === 'monthly' ? await this.monthly(user, month) : await this.daily(user, date);
    const label = report.period === 'DAILY' ? report.date : report.month;
    if (normalizedFormat === 'csv') return { buffer: Buffer.from(`\ufeff${this.toCsv(report)}`, 'utf8'), contentType: 'text/csv; charset=utf-8', fileName: `tea-report-${label}.csv` };
    if (normalizedFormat === 'xlsx') return { buffer: await this.toExcel(report), contentType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', fileName: `tea-report-${label}.xlsx` };
    return { buffer: await this.toPdf(report), contentType: 'application/pdf', fileName: `tea-report-${label}.pdf` };
  }

  private async buildReport(user: AuthenticatedUser, period: ReportPeriod): Promise<ReportResponse> {
    const shopId = this.requireShop(user);
    const [products, movements, sales, prices] = await Promise.all([
      this.prisma.product.findMany({
        where: { shopId },
        include: { packaging: { orderBy: { weightKg: 'asc' } } },
        orderBy: { sku: 'asc' },
      }),
      this.prisma.stockMovement.findMany({
        where: { shopId, transactionDate: { gte: period.start, lt: period.end } },
        include: {
          product: { select: { name: true } },
          packaging: { select: { weightKg: true } },
          createdBy: { select: { fullName: true } },
        },
        orderBy: [{ transactionDate: 'asc' }, { createdAt: 'asc' }],
      }),
      this.prisma.sale.findMany({
        where: { shopId, transactionDate: { gte: period.start, lt: period.end } },
        include: {
          createdBy: { select: { fullName: true } },
          items: { include: { product: { select: { name: true } } } },
        },
        orderBy: [{ transactionDate: 'asc' }, { createdAt: 'asc' }],
      }),
      this.prisma.dailyPrice.findMany({
        where: { shopId, effectiveDate: { gte: period.start, lt: period.end } },
        include: {
          product: { select: { name: true } },
          packaging: { select: { weightKg: true } },
          changedBy: { select: { fullName: true } },
        },
        orderBy: [{ effectiveDate: 'asc' }, { createdAt: 'asc' }],
      }),
    ]);

    const productsMap = new Map<string, ReportProductBreakdown>();
    for (const product of products) {
      productsMap.set(product.id, {
        productId: product.id,
        sku: product.sku,
        productName: product.name,
        currentPackageCount: product.packageCount,
        currentStockKg: this.number(product.currentStockKg),
        stockInPackages: 0,
        stockInKg: 0,
        stockOutPackages: 0,
        stockOutKg: 0,
        salesRevenue: 0,
        packaging: product.packaging.map((item) => this.emptyPackaging(item.id, this.number(item.weightKg), item.packageCount)),
      });
    }

    const stockIn = { packageCount: 0, quantityKg: 0 };
    const stockOut = { packageCount: 0, quantityKg: 0 };
    const transactions: ReportTransaction[] = [];
    for (const movement of movements) {
      const quantityKg = this.number(movement.quantityKg);
      const product = productsMap.get(movement.productId);
      const packaging = product?.packaging.find((item) => item.id === movement.packagingId);
      if (movement.type === StockMovementType.IN) {
        stockIn.packageCount += movement.packageCount;
        stockIn.quantityKg += quantityKg;
        if (product) {
          product.stockInPackages += movement.packageCount;
          product.stockInKg += quantityKg;
        }
        if (packaging) {
          packaging.stockInPackages += movement.packageCount;
          packaging.stockInKg += quantityKg;
        }
      } else {
        stockOut.packageCount += movement.packageCount;
        stockOut.quantityKg += quantityKg;
        if (product) {
          product.stockOutPackages += movement.packageCount;
          product.stockOutKg += quantityKg;
        }
        if (packaging) {
          packaging.stockOutPackages += movement.packageCount;
          packaging.stockOutKg += quantityKg;
          if (movement.amount != null) packaging.salesRevenue += this.number(movement.amount);
        }
      }
      transactions.push({
        id: movement.id,
        transactionDate: this.formatDate(movement.transactionDate),
        createdAt: movement.createdAt,
        type: movement.type === StockMovementType.IN ? 'STOCK_IN' : 'STOCK_OUT',
        stockOutType: movement.stockOutType,
        productName: movement.product.name,
        packagingWeightKg: movement.packaging ? this.number(movement.packaging.weightKg) : null,
        packageCount: movement.packageCount,
        quantityKg,
        amount: movement.amount == null ? null : this.number(movement.amount),
        staffName: movement.createdBy.fullName,
      });
    }

    let salesRevenue = 0;
    for (const sale of sales) {
      salesRevenue += this.number(sale.totalAmount);
      for (const item of sale.items) {
        const product = productsMap.get(item.productId);
        if (product) product.salesRevenue += this.number(item.amount);
      }
      transactions.push({
        id: sale.id,
        transactionDate: this.formatDate(sale.transactionDate),
        createdAt: sale.createdAt,
        type: 'SALE',
        stockOutType: 'SALE',
        productName: sale.items.length === 1 ? sale.items[0].product.name : null,
        packagingWeightKg: null,
        packageCount: null,
        quantityKg: sale.items.reduce((total, item) => total + this.number(item.quantityKg), 0),
        amount: this.number(sale.totalAmount),
        staffName: sale.createdBy.fullName,
      });
    }

    const priceHistory: ReportPriceHistory[] = prices.map((price) => ({
      id: price.id,
      effectiveDate: this.formatDate(price.effectiveDate),
      productName: price.product.name,
      packagingWeightKg: this.number(price.packaging.weightKg),
      purchasePricePerKg: this.number(price.purchasePricePerKg),
      sellingPricePerKg: this.number(price.sellingPricePerKg),
      changedBy: price.changedBy.fullName,
      createdAt: price.createdAt,
    }));
    transactions.sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());
    const productsBreakdown = [...productsMap.values()];
    if (period.period === 'DAILY') {
      return {
        period: 'DAILY',
        date: period.label,
        stockIn,
        stockOut,
        salesRevenue,
        currentInventoryKg: productsBreakdown.reduce((total, item) => total + item.currentStockKg, 0),
        currentPackageCount: productsBreakdown.reduce((total, item) => total + item.currentPackageCount, 0),
        products: productsBreakdown,
        transactions,
        priceHistory,
      };
    }

    const dailySummaries = this.makeDailySummaries(period, movements, sales);
    return {
      period: 'MONTHLY',
      month: period.label,
      stockIn,
      stockOut,
      salesRevenue,
      currentInventoryKg: productsBreakdown.reduce((total, item) => total + item.currentStockKg, 0),
      currentPackageCount: productsBreakdown.reduce((total, item) => total + item.currentPackageCount, 0),
      products: productsBreakdown,
      dailySummaries,
      transactions,
      priceHistory,
    };
  }

  private makeDailySummaries(period: ReportPeriod, movements: Array<{ transactionDate: Date; type: StockMovementType; quantityKg: Prisma.Decimal; packageCount: number }>, sales: Array<{ transactionDate: Date; totalAmount: Prisma.Decimal }>): ReportDailySummary[] {
    const summaries = new Map<string, ReportDailySummary>();
    for (let date = new Date(period.start); date < period.end; date.setUTCDate(date.getUTCDate() + 1)) {
      const key = this.formatDate(date);
      summaries.set(key, { date: key, stockInKg: 0, stockInPackages: 0, stockOutKg: 0, stockOutPackages: 0, salesRevenue: 0 });
    }
    for (const movement of movements) {
      const summary = summaries.get(this.formatDate(movement.transactionDate));
      if (!summary) continue;
      if (movement.type === StockMovementType.IN) {
        summary.stockInKg += this.number(movement.quantityKg);
        summary.stockInPackages += movement.packageCount;
      } else {
        summary.stockOutKg += this.number(movement.quantityKg);
        summary.stockOutPackages += movement.packageCount;
      }
    }
    for (const sale of sales) {
      const summary = summaries.get(this.formatDate(sale.transactionDate));
      if (summary) summary.salesRevenue += this.number(sale.totalAmount);
    }
    return [...summaries.values()];
  }

  private emptyPackaging(id: string, weightKg: number, packageCount: number): ReportPackagingBreakdown {
    return { id, weightKg, currentPackageCount: packageCount, currentStockKg: weightKg * packageCount, stockInPackages: 0, stockInKg: 0, stockOutPackages: 0, stockOutKg: 0, salesRevenue: 0 };
  }

  private toCsv(report: ReportResponse): string {
    const rows: string[][] = [['လက်ဖက်စတော့ မန်နေဂျာ အစီရင်ခံစာ'], ['ကာလ', report.period === 'DAILY' ? report.date : report.month], [], ['အနှစ်ချုပ်', 'တန်ဖိုး'], ['စတော့အဝင် (kg)', `${report.stockIn.quantityKg}`], ['စတော့အဝင် (ထုပ်)', `${report.stockIn.packageCount}`], ['စတော့အထွက် (kg)', `${report.stockOut.quantityKg}`], ['စတော့အထွက် (ထုပ်)', `${report.stockOut.packageCount}`], ['ရောင်းအား', `${report.salesRevenue}`], ['လက်ရှိလက်ကျန် (kg)', `${report.currentInventoryKg}`], ['လက်ရှိထုပ်အရေအတွက်', `${report.currentPackageCount}`], [], ['ထုတ်ကုန်', 'SKU', 'လက်ကျန် kg', 'လက်ကျန်ထုပ်', 'အဝင် kg', 'အထွက် kg', 'ရောင်းအား']];
    for (const product of report.products) rows.push([product.productName, product.sku, `${product.currentStockKg}`, `${product.currentPackageCount}`, `${product.stockInKg}`, `${product.stockOutKg}`, `${product.salesRevenue}`]);
    if (report.period === 'MONTHLY') {
      rows.push([], ['နေ့စဉ်အကျဉ်းချုပ်', 'အဝင် kg', 'အထွက် kg', 'ရောင်းအား']);
      for (const day of report.dailySummaries) rows.push([day.date, `${day.stockInKg}`, `${day.stockOutKg}`, `${day.salesRevenue}`]);
    }
    return rows.map((row) => row.map((value) => this.csvCell(value)).join(',')).join('\n');
  }

  private async toExcel(report: ReportResponse): Promise<Buffer> {
    // Keep export-only dependencies out of the report calculation path and Jest's normal module graph.
    const ExcelJS = require('exceljs') as typeof import('exceljs');
    const workbook = new ExcelJS.Workbook();
    const summary = workbook.addWorksheet('အနှစ်ချုပ်');
    summary.addRows([['လက်ဖက်စတော့ မန်နေဂျာ အစီရင်ခံစာ'], ['ကာလ', report.period === 'DAILY' ? report.date : report.month], [], ['အညွှန်း', 'တန်ဖိုး'], ['စတော့အဝင် kg', report.stockIn.quantityKg], ['စတော့အဝင် ထုပ်', report.stockIn.packageCount], ['စတော့အထွက် kg', report.stockOut.quantityKg], ['စတော့အထွက် ထုပ်', report.stockOut.packageCount], ['ရောင်းအား', report.salesRevenue], ['လက်ရှိလက်ကျန် kg', report.currentInventoryKg], ['လက်ရှိထုပ်အရေအတွက်', report.currentPackageCount]]);
    const products = workbook.addWorksheet('ထုတ်ကုန်ခွဲခြမ်း');
    products.addRow(['ထုတ်ကုန်', 'SKU', 'လက်ကျန် kg', 'လက်ကျန်ထုပ်', 'အဝင် kg', 'အထွက် kg', 'ရောင်းအား']);
    for (const item of report.products) products.addRow([item.productName, item.sku, item.currentStockKg, item.currentPackageCount, item.stockInKg, item.stockOutKg, item.salesRevenue]);
    if (report.period === 'MONTHLY') {
      const daily = workbook.addWorksheet('နေ့စဉ်အကျဉ်းချုပ်');
      daily.addRow(['ရက်စွဲ', 'အဝင် kg', 'အထွက် kg', 'ရောင်းအား']);
      for (const item of report.dailySummaries) daily.addRow([item.date, item.stockInKg, item.stockOutKg, item.salesRevenue]);
    }
    const history = workbook.addWorksheet('စျေးနှုန်းမှတ်တမ်း');
    history.addRow(['ရက်စွဲ', 'ထုတ်ကုန်', 'ထုပ်ပိုး kg', 'ဝယ်ဈေး/ထုပ်', 'ရောင်းဈေး/ထုပ်', 'ပြင်ဆင်သူ']);
    for (const item of report.priceHistory) history.addRow([item.effectiveDate, item.productName, item.packagingWeightKg, item.purchasePricePerKg, item.sellingPricePerKg, item.changedBy]);
    for (const sheet of workbook.worksheets) sheet.columns.forEach((column) => { column.width = Math.min(28, Math.max(14, (column.header?.toString().length ?? 12) + 4)); });
    const result = await workbook.xlsx.writeBuffer();
    return Buffer.from(result);
  }

  private async toPdf(report: ReportResponse): Promise<Buffer> {
    // PDF generation is loaded only when a PDF export is requested.
    const PDFDocument = require('pdfkit') as typeof import('pdfkit');
    const document = new PDFDocument({ size: 'A4', margin: 40 });
    const chunks: Buffer[] = [];
    const fontPath = path.join(process.cwd(), 'node_modules/@fontsource/noto-sans-myanmar/files/noto-sans-myanmar-myanmar-400-normal.woff');
    document.font(fontPath).fontSize(16).text('လက်ဖက်စတော့ မန်နေဂျာ အစီရင်ခံစာ');
    document.moveDown(0.5).fontSize(10).text(`ကာလ: ${report.period === 'DAILY' ? report.date : report.month}`);
    document.moveDown().fontSize(12).text('အနှစ်ချုပ်');
    document.fontSize(10).text(`စတော့အဝင်: ${report.stockIn.quantityKg} kg / ${report.stockIn.packageCount} ထုပ်`);
    document.text(`စတော့အထွက်: ${report.stockOut.quantityKg} kg / ${report.stockOut.packageCount} ထုပ်`);
    document.text(`ရောင်းအား: ${report.salesRevenue} ကျပ်`);
    document.text(`လက်ရှိလက်ကျန်: ${report.currentInventoryKg} kg / ${report.currentPackageCount} ထုပ်`);
    document.moveDown().fontSize(12).text('ထုတ်ကုန်ခွဲခြမ်း');
    document.fontSize(9);
    for (const product of report.products) document.text(`${product.productName} (${product.sku}) — လက်ကျန် ${product.currentStockKg} kg, အဝင် ${product.stockInKg} kg, အထွက် ${product.stockOutKg} kg, ရောင်းအား ${product.salesRevenue} ကျပ်`);
    if (report.period === 'MONTHLY') {
      document.moveDown().fontSize(12).text('နေ့စဉ်အကျဉ်းချုပ်').fontSize(9);
      for (const day of report.dailySummaries.filter((item) => item.stockInKg || item.stockOutKg || item.salesRevenue)) document.text(`${day.date} — အဝင် ${day.stockInKg} kg, အထွက် ${day.stockOutKg} kg, ရောင်းအား ${day.salesRevenue} ကျပ်`);
    }
    document.end();
    return new Promise((resolve, reject) => {
      document.on('data', (chunk: Buffer) => chunks.push(chunk));
      document.on('end', () => resolve(Buffer.concat(chunks)));
      document.on('error', reject);
    });
  }

  private csvCell(value: string): string {
    const normalized = value.replaceAll('"', '""');
    return /[",\n]/.test(normalized) ? `"${normalized}"` : normalized;
  }

  private dailyPeriod(value: string): ReportPeriod {
    const start = this.parseDate(value);
    return { start, end: new Date(start.getTime() + 24 * 60 * 60 * 1000), label: value, period: 'DAILY' };
  }

  private monthlyPeriod(value: string): ReportPeriod {
    if (!/^\d{4}-\d{2}$/.test(value)) throw new BadRequestException('Month must be YYYY-MM.');
    const start = new Date(`${value}-01T00:00:00.000Z`);
    if (Number.isNaN(start.getTime())) throw new BadRequestException('Month is invalid.');
    const end = new Date(Date.UTC(start.getUTCFullYear(), start.getUTCMonth() + 1, 1));
    return { start, end, label: value, period: 'MONTHLY' };
  }

  private parseDate(value: string): Date {
    if (!/^\d{4}-\d{2}-\d{2}$/.test(value)) throw new BadRequestException('Date must be YYYY-MM-DD.');
    const date = new Date(`${value}T00:00:00.000Z`);
    if (Number.isNaN(date.getTime()) || this.formatDate(date) !== value) throw new BadRequestException('Date is invalid.');
    return date;
  }

  private formatDate(value: Date): string { return value.toISOString().slice(0, 10); }
  private formatMonth(value: Date): string { return value.toISOString().slice(0, 7); }
  private number(value: unknown): number { return value == null ? 0 : Number(value); }
  private requireShop(user: AuthenticatedUser): string { if (!user.shopId) throw new ConflictException('Your account is not linked to a shop.'); return user.shopId; }
}
