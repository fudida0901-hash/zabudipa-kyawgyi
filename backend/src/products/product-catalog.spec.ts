import { PRODUCT_CATALOG } from './product-catalog';

describe('PRODUCT_CATALOG', () => {
  it('contains exactly the approved products and package sizes', () => {
    expect(PRODUCT_CATALOG).toEqual([
      { sku: '910', name: '910', packageWeightsKg: [50] },
      { sku: '911', name: '911', packageWeightsKg: [50] },
      { sku: '912', name: '912', packageWeightsKg: [50] },
      { sku: '824 TG', name: '824 TG', packageWeightsKg: [50] },
      { sku: '950', name: '950', packageWeightsKg: [5, 25] },
      { sku: '951', name: '951', packageWeightsKg: [25] },
      { sku: '952', name: '952', packageWeightsKg: [25] },
      { sku: '953', name: '953', packageWeightsKg: [25] },
      { sku: '950 SG Win', name: '950 SG Win', packageWeightsKg: [5, 25] },
      { sku: '951 SG', name: '951 SG', packageWeightsKg: [25] },
      { sku: '952 SG', name: '952 SG', packageWeightsKg: [25] },
      { sku: '751', name: '751', packageWeightsKg: [5, 25] },
      { sku: '757', name: '757', packageWeightsKg: [5, 25] },
      { sku: '917', name: '917', packageWeightsKg: [5] },
      { sku: '751 S6', name: '751 S6', packageWeightsKg: [5, 25] },
    ]);
  });
});
