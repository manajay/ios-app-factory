function ItemList(props) {
  const [items, setItems] = FlexKit.useState([]);

  FlexKit.useEffect(() => {
    FlexKit.Network.httpGet('/api/items')
      .then(data => setItems(data.items));
  }, []);

  return (
    <View style={styles.container}>
      <Text style={styles.title}>{props.title}</Text>
      <ListView
        data={items}
        renderItem={(item, index) => (
          <View style={styles.row}>
            <Text style={styles.name}>{item.name}</Text>
            <Text style={styles.price}>{item.price}</Text>
          </View>
        )}
      />
    </View>
  );
}

const styles = FlexKit.StyleSheet.create({
  container: { padding: 16 },
  title: { fontSize: 24, fontWeight: 'bold' },
  row: { flexDirection: 'row', justifyContent: 'space-between', padding: 8 },
  name: { fontSize: 16 },
  price: { fontSize: 16, color: '#e44' },
});
